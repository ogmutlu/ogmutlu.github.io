import SubVerso.Compat
import SubVerso.Highlighting
import SubVerso.Highlighting.Anchors
import SubVerso.Module
import Verso.Code.Highlighted
import Verso.Code.Highlighted.WebAssets
import Verso.Output.Html.CssVars

/-!
Copies the Zola site and replaces each `lean4` code block in its Markdown with Verso's interactive
HTML. Lean checks the blocks on the way, so a proof that doesn't compile fails the build.

The blocks of one file are checked in order and share an environment: later blocks can use earlier
definitions, and only the first block can have imports.

A `lean4, from=Name` block shows parts of `verso/Posts/Name.lean` instead. Each of its lines names a
definition, or a passage between `-- ANCHOR: name` and `-- ANCHOR_END: name` comments.
-/

open Lean Elab
open SubVerso
open SubVerso.Highlighting (Highlighted)
open Verso.Code Verso.Code.Highlighted
open Verso.Output (Html)
open System (FilePath)

/-- Where readers can see the Lean files that posts embed. -/
def sourceUrl := "https://github.com/ogmutlu/bloguz/blob/main"

/-- A run of Markdown to keep as it is, or a `lean4` block whose code starts on the given line. -/
inductive Piece where
  | markdown (text : String)
  /-- Code to check and show -/
  | lean (firstLine : Nat) (code : String)
  /-- Names of things to show from a module in `verso/Posts/` -/
  | embed (firstLine : Nat) (module : String) (names : String)

/-- The length of the code fence that starts a line, or 0. Indented fences don't count. -/
def fenceLength (line : String) (char : Char) : Nat :=
  let length := line.toList.takeWhile (· == char) |>.length
  if length ≥ 3 then length else 0

/--
Reads the text after an opening fence. Returns `none` if the block is Zola's to render, and
otherwise the module named by `from=`, if any.
-/
def leanFence? (info : String) : Option (Option String) :=
  match info.splitOn "," |>.map (·.trimAscii.copy) with
  | ["lean4"] => some none
  | ["lean4", option] => (option.dropPrefix? "from=").map (some ·.trimAscii.copy)
  | _ => none

/-- Splits Markdown into `lean4` blocks and everything else. Other code blocks are left alone. -/
def splitMarkdown (contents : String) : Array Piece := Id.run do
  let mut pieces := #[]
  let mut text := ""
  -- The character and length of the open fence, and for `lean4` its first line and module
  let mut fence? : Option (Char × Nat × Option (Nat × Option String)) := none
  let mut code := ""
  let mut number := 0
  for line in contents.splitOn "\n" do
    number := number + 1
    match fence? with
    | some (char, length, lean?) =>
      let isEnd := fenceLength line char ≥ length && line.toList.all fun c => c == char || c.isWhitespace
      if let some (first, module?) := lean? then
        if isEnd then
          pieces := pieces.push <| match module? with
            | some module => .embed first module code
            | none => .lean first code.trimAsciiEnd.copy
          code := ""
        else
          code := code ++ line ++ "\n"
      else
        text := text ++ line ++ "\n"
      if isEnd then fence? := none
    | none =>
      let char := if line.startsWith "~" then '~' else '`'
      let length := fenceLength line char
      let lean? := if length > 0 then leanFence? (String.ofList (line.toList.drop length)) else none
      if length > 0 then fence? := some (char, length, lean?.map (number + 1, ·))
      if lean?.isSome then
        pieces := pieces.push (.markdown text)
        text := ""
      else
        text := text ++ line ++ "\n"
  -- `splitOn` yields one more line than there are line breaks
  return pieces.push (.markdown (text.dropEnd 1).copy)

/-- Whether the TOML front matter sets `draft = true`. -/
def isDraft (contents : String) : Bool :=
  match contents.splitOn "+++" with
  | _ :: frontMatter :: _ =>
    frontMatter.splitOn "\n" |>.any fun line => String.ofList (line.toList.filter (!·.isWhitespace)) == "draft=true"
  | _ => false

/--
Checks one block and returns its highlighted code, the state for the next block, and whether it
had errors. Blank lines take the place of the preceding Markdown, so that messages have the line
numbers of the Markdown file.
-/
unsafe def checkBlock (file : FilePath) (firstLine : Nat) (code : String)
    (previous? : Option Command.State) : IO (Highlighted × Command.State × Bool) := do
  let contents := "".pushn '\n' (firstLine - 1) ++ code
  let inputCtx := Parser.mkInputContext contents file.toString
  let (header, parserState, messages) ← Parser.parseHeader inputCtx
  let imports := headerToImports header
  let initial ← do
    if let some previous := previous? then
      if imports.any (·.module != `Init) then
        throw <| .userError s!"{file}:{firstLine}: only the first lean4 block of a file can have imports"
      pure { env := previous.env, scopes := previous.scopes, maxRecDepth := defaultMaxRecDepth, messages }
    else
      -- Importing turns this off again, and each file has its own imports
      enableInitializersExecution
      let env ← Compat.importModules imports {}
      let state : Command.State := { env, maxRecDepth := defaultMaxRecDepth, messages }
      let scopes := state.scopes.map fun scope => { scope with opts := scope.opts.setBool `pp.tagAppFns true }
      pure { state with scopes }
  let state ← IO.mkRef { commandState := initial, parserState, cmdPos := parserState.pos }
  let result ← Compat.Frontend.processCommands header { inputCtx } state
  let mut failed := false
  for message in result.headerMessages.toList ++ result.items.toList.flatMap (·.messages.toList) do
    if message.severity == .information then continue
    failed := failed || message.severity == .error
    IO.eprint (← message.toString)
  let highlighted ← Frontend.runCommandElabM
    (Command.liftTermElabM <| Highlighting.highlightFrontendResult (result.updateLeading contents))
    { inputCtx } state
  return (.seq highlighted, (← state.get).commandState, failed)

/-- A Lean file in `verso/Posts/` that posts can embed parts of. -/
structure Source where
  /-- The path inside the site, for messages and links -/
  path : FilePath
  /-- The definitions of each command, with the code and the first and last line -/
  commands : Array (Array Name × Highlighted × Nat × Nat)
  /-- The passages marked with `ANCHOR` comments, in the same form -/
  passages : Array (String × Highlighted × Nat × Nat)

/-- Drops blank lines and comments before the first real token. Doc comments stay. -/
partial def dropLeadingComments (code : Highlighted) : Highlighted :=
  (go code).1
where
  /-- Also returns whether the first real token was found. -/
  go : Highlighted → Highlighted × Bool
    | .text str => if str.all Char.isWhitespace then (.empty, false) else (.text str, true)
    | .token ⟨.commentDelim, _⟩ | .token ⟨.lineComment, _⟩ | .token ⟨.blockComment, _⟩ => (.empty, false)
    | .seq parts => Id.run do
      for h : i in [0:parts.size] do
        let (part, found) := go parts[i]
        if found then return (.seq (#[part] ++ parts.extract (i + 1) parts.size), true)
      return (.empty, false)
    | code => (code, true)

/-- Removes the indentation that all lines have in common. -/
def removeIndentation (code : Highlighted) : Highlighted :=
  let indents := code.toString.splitOn "\n" |>.filterMap fun line =>
    let rest := line.toList.dropWhile (· == ' ')
    if rest.all Char.isWhitespace then none else some (line.length - rest.length)
  code.deIndent (indents.min?.getD 0)

/-- Finds the first and last line of each marked passage. -/
def passageLines (contents : String) : Std.HashMap String (Nat × Nat) := Id.run do
  let mut lines := {}
  let mut number := 0
  for line in contents.splitOn "\n" do
    number := number + 1
    match Highlighting.anchor? line with
    | .ok (name, true) => lines := lines.insert name (number + 1, number + 1)
    | .ok (name, false) => lines := lines.modify name fun (first, _) => (first, number - 1)
    | .error _ => pure ()
  return lines

/--
Has Lake check a module of `verso/Posts/` and export its highlighted code. Lake reports errors in the
module itself, and only does the work again when the module or its imports have changed.
-/
def loadSource (site : FilePath) (module : String) : IO Source := do
  let verso := site / "verso"
  let name := `Posts ++ module.toName
  let path := modToFilePath "verso" name "lean"
  unless ← (site / path).pathExists do
    throw <| .userError s!"{path} doesn't exist"
  let lake ← IO.Process.spawn { cmd := "lake", args := #["build", "--quiet", s!"+{name}:highlighted"], cwd := verso }
  unless (← lake.wait) == 0 do
    throw <| .userError s!"{path} has errors"
  let exported := modToFilePath (verso / ".lake" / "build" / "highlighted") name "json"
  let exported ← IO.ofExcept <| Json.parse (← IO.FS.readFile exported) >>= Module.Module.fromJson?
  -- Marking each command as a passage of its own makes `anchored` remove the markers inside it, even
  -- if a passage spans several commands.
  let key (i : Nat) := s!"<command {i}>"
  let marked := exported.items.mapIdx fun i item =>
    .seq #[.text s!"-- ANCHOR: {key i}\n", item.code, .text s!"-- ANCHOR_END: {key i}\n"]
  let { anchors, .. } ← match (Highlighted.seq marked).anchored (proofStates := false) with
    | .ok examples => pure examples
    | .error message => throw <| .userError s!"{path}: {message}"
  let mut commands := #[]
  for h : i in [0:exported.items.size] do
    let item := exported.items[i]
    if let (some code, some (first, last)) := (anchors.get? (key i), item.range) then
      commands := commands.push (item.defines, dropLeadingComments code, first.line, last.line)
  let lines := passageLines (← IO.FS.readFile (site / path))
  let passages := lines.toArray.filterMap fun (name, first, last) =>
    (anchors.get? name).map (name, ·, first, last)
  return { path, commands, passages }

/-- Finds a passage or definition. The namespace of a definition can be left out if that is unambiguous. -/
def Source.find (source : Source) (name : String) : Except String (Highlighted × Nat × Nat) := do
  if let some (_, found) := source.passages.find? (·.1 == name) then return found
  if let some (_, found) := source.commands.find? (·.1.contains name.toName) then return found
  let found := source.commands.filter (·.1.any (name.toName.isSuffixOf ·))
  if h : found.size = 1 then return found[0].2
  if found.size > 1 then
    let names := found.flatMap (·.1.filter (name.toName.isSuffixOf ·)) |>.map toString
    throw s!"`{name}` could be any of {", ".intercalate names.toList} in {source.path}"
  let names := source.passages.map (·.1) ++ source.commands.flatMap (·.1.map toString)
  throw s!"{source.path} has no definition or passage named `{name}`. It has: {", ".intercalate names.toList}"

/-- The element that holds a page's hover texts, which `code.js` reads. -/
def hoversId := "lean-hovers"

/-- Replaces the `lean4` blocks of a Markdown file. Returns the new text and whether there were errors. -/
unsafe def convert (site file : FilePath) (contents : String) : IO (String × Bool) := do
  let mut out := ""
  let mut failed := false
  let mut leanState? := none
  let mut sources : Std.HashMap String Source := {}
  let mut htmlState : Hover.State Html := {}
  let context : HighlightHtmlM.Context .none :=
    { linkTargets := {}, traverseContext := (), definitionIds := {}, options := {} }
  -- Markdown leaves everything up to `</pre>` alone, including blank lines
  let render (firstLine : Nat) (code : Highlighted) (state : Hover.State Html) :=
    let (html, state) := code.blockHtml s!"line-{firstLine}" |>.run context |>.run state
    ((Html.tag "pre" #[("class", "lean-block")] html).asString.trimAscii.copy ++ "\n", state)
  for piece in splitMarkdown contents do
    match piece with
    | .markdown text => out := out ++ text
    | .lean firstLine code =>
      let (highlighted, leanState, blockFailed) ← checkBlock file firstLine code leanState?
      leanState? := some leanState
      failed := failed || blockFailed
      let (html, htmlState') := render firstLine highlighted htmlState
      htmlState := htmlState'
      out := out ++ html
    | .embed firstLine module names =>
      try
        let source ← match sources.get? module with
          | some source => pure source
          | none => loadSource site module
        sources := sources.insert module source
        let names := names.splitOn "\n" |>.map (·.trimAscii.copy) |>.filter (!·.isEmpty)
        if names.isEmpty then throw <| .userError "this block should name at least one definition"
        let found ← names.mapM fun name => IO.ofExcept (source.find name)
        let code := found.map fun (code, _) => (removeIndentation code).trim
        let (html, htmlState') := render firstLine (.seq (code.intersperse (.text "\n\n")).toArray) htmlState
        htmlState := htmlState'
        let lines := match found with
          | [(_, first, last)] => if first == last then s!"#L{first}" else s!"#L{first}-L{last}"
          | _ => ""
        let link := s!"<a href=\"{sourceUrl}/{source.path}{lines}\">Full file on GitHub</a>"
        -- The blank line ends the HTML, so that Markdown can follow
        out := out ++ html ++ s!"<p class=\"lean-source\">{link}</p>\n\n"
      catch error =>
        IO.eprintln s!"{file}:{firstLine}: error: {error}"
        failed := true
  if leanState?.isSome || !sources.isEmpty then
    let hovers := htmlState.dedup.docJson.compress.replace "</" "<\\/"
    out := out ++ s!"\n<script type=\"application/json\" id=\"{hoversId}\">{hovers}</script>\n"
  return (out, failed)

/-- Writes the scripts and styles for interactive code, which `templates/page.html` loads. -/
def writeAssets (dir : FilePath) : IO Unit := do
  IO.FS.createDirAll dir
  let hovers := s!"Promise.resolve(JSON.parse(document.getElementById(\"{hoversId}\").textContent))"
  IO.FS.writeFile (dir / "code.js") <| "\n".intercalate
    [WebAssets.popper, WebAssets.tippy, WebAssets.marked, highlightingJs hovers]
  IO.FS.writeFile (dir / "code.css") <| "\n".intercalate
    [Verso.Output.Html.«verso-vars.css», WebAssets.tippy.border.css, highlightingStyle]

unsafe def main (args : List String) : IO UInt32 := do
  let [site, dest] := args | do
    IO.eprintln "Usage: lake exe snippets SITE DEST"
    return 2
  let site : FilePath := site
  let dest : FilePath := dest
  if ← dest.pathExists then
    IO.eprintln s!"{dest} already exists. Remove it first, so that no old files end up in the site."
    return 2
  initSearchPath (← findSysroot)
  let mut failed := false
  IO.FS.createDirAll dest
  IO.FS.writeFile (dest / "zola.toml") (← IO.FS.readFile (site / "zola.toml"))
  for dir in ["content", "static", "templates"] do
    IO.FS.createDirAll (dest / dir)
    for path in ← (site / dir).walkDir do
      -- The path inside the site, which also names the file in Lean's messages
      let file : FilePath := ⟨(path.toString.drop (site.toString.length + 1)).copy⟩
      if ← path.isDir then
        IO.FS.createDirAll (dest / file)
        continue
      if let some parent := (dest / file).parent then IO.FS.createDirAll parent
      if dir == "content" && path.extension == some "md" then
        let contents ← IO.FS.readFile path
        if !isDraft contents then
          let (contents, fileFailed) ← convert site file contents
          failed := failed || fileFailed
          IO.FS.writeFile (dest / file) contents
          continue
      IO.FS.writeBinFile (dest / file) (← IO.FS.readBinFile path)
  writeAssets (dest / "static" / "verso")
  if failed then
    IO.eprintln "Fix the errors above. For code that shouldn't be checked, use a `lean` block instead of `lean4`."
    return 1
  return 0
