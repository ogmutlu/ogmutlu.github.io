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

In posts with `math = true`, formulas between dollar signs become MathML. `mathml.py` converts them.
-/

open Lean Elab
open SubVerso
open SubVerso.Highlighting (Highlighted)
open Verso.Code Verso.Code.Highlighted
open Verso.Output (Html)
open System (FilePath)

/-- Where readers can see the Lean files that posts embed. -/
def sourceUrl := "https://github.com/ogmutlu/ogmutlu.github.io/blob/main"

/-- A part of a Markdown file. Text and code start on the given line. -/
inductive Piece where
  /-- Text that can contain formulas -/
  | markdown (firstLine : Nat) (text : String)
  /-- Front matter and code blocks to keep as they are -/
  | verbatim (text : String)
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

/-- Splits a Markdown file into text, `lean4` blocks, and parts to leave alone. -/
def splitMarkdown (contents : String) : Array Piece := Id.run do
  let mut pieces := #[]
  let mut text := ""
  let mut textLine := 1
  -- The character and length of the open fence, and for `lean4` its first line and module
  let mut fence? : Option (Char × Nat × Option (Nat × Option String)) := none
  let mut code := ""
  let mut number := 0
  let block (lean? : Option (Nat × Option String)) (code : String) : Piece :=
    match lean? with
    | some (first, some module) => .embed first module code
    | some (first, none) => .lean first code.trimAsciiEnd.copy
    | none => .verbatim code
  for line in contents.splitOn "\n" do
    number := number + 1
    match fence? with
    | some (char, length, lean?) =>
      let isEnd := fenceLength line char ≥ length && line.toList.all fun c => c == char || c.isWhitespace
      if !isEnd || lean?.isNone then code := code ++ line ++ "\n"
      if isEnd then
        pieces := pieces.push (block lean? code)
        fence? := none
        textLine := number + 1
    | none =>
      -- Front matter works like a code block fenced with `+++`
      let char := if line.startsWith "~" then '~' else if number == 1 && line.startsWith "+" then '+' else '`'
      let length := fenceLength line char
      if length > 0 then
        let lean? := leanFence? (String.ofList (line.toList.drop length))
        fence? := some (char, length, lean?.map (number + 1, ·))
        pieces := pieces.push (.markdown textLine text)
        text := ""
        code := if lean?.isSome then "" else line ++ "\n"
      else
        text := text ++ line ++ "\n"
  -- `splitOn` yields one more line than there are line breaks
  return pieces.push <| match fence? with
    | some (_, _, lean?) => block lean? (code.dropEnd 1).copy
    | none => .markdown textLine (text.dropEnd 1).copy

/-- Whether the TOML front matter sets an option such as `draft = true`. -/
def isEnabled (option contents : String) : Bool :=
  match contents.splitOn "+++" with
  | _ :: frontMatter :: _ =>
    frontMatter.splitOn "\n" |>.any fun line =>
      String.ofList (line.toList.filter (!·.isWhitespace)) == s!"{option}=true"
  | _ => false

/-- LaTeX between `$` or `$$`, and the line where it starts. -/
structure Formula where
  latex : String
  display : Bool
  firstLine : Nat

/--
Finds the formulas in Markdown text and returns them with the text before each one, and the text after
the last one. Code in backticks and escaped characters such as `\\$` are left alone. Fails with the
line of a formula that doesn't end in its paragraph.
-/
def findFormulas (firstLine : Nat) (text : String) : Except Nat (Array (String × Formula) × String) := do
  let chars := text.toList.toArray
  let run (i : Nat) (char : Char) : Nat := Id.run do
    let mut j := i
    while chars[j]? == some char do j := j + 1
    return j - i
  let slice (i j : Nat) : String := String.ofList (chars.extract i j).toList
  let mut found := #[]
  let mut start := 0
  let mut line := firstLine
  let mut i := 0
  while i < chars.size do
    let mut next := i + 1
    if chars[i]! == '\\' then
      next := i + 2
    else if chars[i]! == '`' then
      -- Code ends at the next run of as many backticks
      let length := run i '`'
      next := i + length
      let mut j := next
      while j < chars.size do
        let closing := run j '`'
        if closing == length then
          next := j + length
          break
        j := j + max closing 1
    else if chars[i]! == '$' then
      let length := min (run i '$') 2
      let mut depth : Int := 0
      let mut j := i + length
      let mut end? := none
      while j < chars.size do
        let char := chars[j]!
        if char == '\\' then
          j := j + 2
          continue
        if char == '{' then depth := depth + 1
        if char == '}' then depth := depth - 1
        if char == '\n' && ((chars.toList.drop (j + 1)).takeWhile (· != '\n')).all Char.isWhitespace then break
        if char == '$' && depth ≤ 0 && run j '$' ≥ length then
          end? := some j
          break
        j := j + 1
      let some stop := end? | throw line
      found := found.push (slice start i, { latex := slice (i + length) stop, display := length == 2, firstLine := line })
      next := stop + length
      start := next
    line := line + (chars.extract i next).count '\n'
    i := next
  return (found, slice start chars.size)

/-- The program that converts formulas. It starts with the first post that needs it. -/
abbrev MathProcess := IO.Process.Child { stdin := .piped, stdout := .piped }

/-- Converts all formulas of a file to MathML, or returns the line and message of an error. -/
def convertFormulas (process : IO.Ref (Option MathProcess)) (site : FilePath) (formulas : Array Formula) :
    IO (Except (Nat × String) (Array String)) := do
  let child ← match ← process.get with
    | some child => pure child
    | none =>
      IO.Process.spawn {
        cmd := "uv", args := #["run", "--quiet", "--script", (site / "verso" / "mathml.py").toString]
        stdin := .piped, stdout := .piped }
  process.set (some child)
  child.stdin.putStrLn (toJson (formulas.map fun formula => (formula.latex, formula.display))).compress
  child.stdin.flush
  let answer ← child.stdout.getLine
  if answer.isEmpty then throw <| .userError "verso/mathml.py stopped. It needs uv to run: https://docs.astral.sh/uv/"
  let answer ← IO.ofExcept (Json.parse answer)
  if let .ok mathml := answer.getObjValAs? (Array String) "mathml" then return .ok mathml
  let index ← IO.ofExcept (answer.getObjValAs? Nat "index")
  let offset ← IO.ofExcept (answer.getObjValAs? Nat "offset")
  let message ← IO.ofExcept (answer.getObjValAs? String "error")
  let some formula := formulas[index]? | throw <| .userError message
  return .error (formula.firstLine + ((formula.latex.toList.take offset).count '\n'), message)

/-- Writes punctuation outside of tags as character references, so that Markdown doesn't act on it. -/
def protectFromMarkdown (html : String) : String := Id.run do
  let mut out := ""
  let mut inTag := false
  for char in html.toList do
    if char == '<' then inTag := true
    if inTag || char.val ≥ 128 || char.isAlphanum || char == ' ' || char == '&' || char == '#' || char == ';' then
      out := out.push char
    else
      out := out ++ s!"&#{char.val};"
    if char == '>' then inTag := false
  return out

/--
The HTML for a formula. Also moves an opening parenthesis from the text before it, and punctuation
from the text after it, into the same element, so that they stay on one line.
-/
def formulaHtml (display : Bool) (mathml before after : String) : String × String × String :=
  let html := protectFromMarkdown mathml
  if display then (before, s!"<span class=\"formula\">{html}</span>", after)
  else
    let opening := if before.endsWith "(" then "(" else ""
    let closing := String.ofList (after.toList.takeWhile (",.;:?!)".contains ·))
    ((before.dropEnd opening.length).copy,
      if opening.isEmpty && closing.isEmpty then html else s!"<span class=\"nowrap\">{opening}{html}{closing}</span>",
      (after.drop closing.length).copy)

/-- Replaces the formulas in the text of a file. Returns the new parts and whether there were errors. -/
def renderFormulas (process : IO.Ref (Option MathProcess)) (site file : FilePath) (pieces : Array Piece) :
    IO (Array Piece × Bool) := do
  let mut texts := #[]
  for piece in pieces do
    let .markdown firstLine text := piece | texts := texts.push (#[], ""); continue
    match findFormulas firstLine text with
    | .ok found => texts := texts.push found
    | .error line =>
      IO.eprintln s!"{file}:{line}: error: this formula has no closing dollar sign. Write \\$ for a dollar sign in the text."
      return (pieces, true)
  let formulas := texts.flatMap (·.1.map (·.2))
  if formulas.isEmpty then return (pieces, false)
  match ← convertFormulas process site formulas with
  | .error (line, message) =>
    IO.eprintln s!"{file}:{line}: error: {message}"
    return (pieces, true)
  | .ok mathml =>
    let mut remaining := mathml.toList
    let mut rendered := #[]
    for piece in pieces, (parts, last) in texts do
      let .markdown firstLine _ := piece | rendered := rendered.push piece; continue
      let mut out := ""
      let mut before := parts[0]?.elim last (·.1)
      for (_, formula) in parts, i in [0:parts.size] do
        let after := parts[i + 1]?.elim last (·.1)
        let (before', html, after') := formulaHtml formula.display remaining.head! before after
        out := out ++ before' ++ html
        before := after'
        remaining := remaining.tail
      rendered := rendered.push (.markdown firstLine (out ++ before))
    return (rendered, false)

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

/-- Replaces the formulas and `lean4` blocks of a file. Returns the new text and whether there were errors. -/
unsafe def convert (process : IO.Ref (Option MathProcess)) (site file : FilePath) (contents : String) :
    IO (String × Bool) := do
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
  let mut pieces := splitMarkdown contents
  if isEnabled "math" contents then
    (pieces, failed) ← renderFormulas process site file pieces
  for piece in pieces do
    match piece with
    | .markdown _ text | .verbatim text => out := out ++ text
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
  let mathProcess ← IO.mkRef none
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
        if !isEnabled "draft" contents then
          let (contents, fileFailed) ← convert mathProcess site file contents
          failed := failed || fileFailed
          IO.FS.writeFile (dest / file) contents
          continue
      IO.FS.writeBinFile (dest / file) (← IO.FS.readBinFile path)
  writeAssets (dest / "static" / "verso")
  if failed then
    IO.eprintln "Fix the errors above. For code that shouldn't be checked, use a `lean` block instead of `lean4`."
    return 1
  return 0
