# Bloguz

Bloguz is a static blog built with [Zola](https://www.getzola.org/). Zola turns Markdown into HTML, dates into a chronological post list, and code fences into highlighted code. [Verso](https://github.com/leanprover/verso) checks `lean4` fences and makes them interactive. [math-core](https://github.com/tmke8/math-core) turns LaTeX formulas into MathML, which browsers display without a script.

## Preview and build

Install [Zola 0.23.6](https://github.com/getzola/zola/releases/tag/v0.23.6), the version used by CI, along with [elan](https://github.com/leanprover/elan), [uv](https://docs.astral.sh/uv/) and rsync. From the repository root, run:

```sh
./serve.sh
```

Open `http://127.0.0.1:8000/`. When you save a file, the script checks the Lean code and formulas again, rebuilds the site, and refreshes the browser after a few seconds. If there is an error, it is printed in the terminal and the last working version stays open until you fix it. Press Ctrl+C in the terminal to stop the preview.

If port 8000 is already in use, run `./serve.sh 8001` and open `http://127.0.0.1:8001/`. Each port has its own preview output under `verso/.lake/build/preview/`.

Use `zola build --base-url https://OWNER.github.io/REPO/` to build the Zola portion locally with the published URL. Lean code is then highlighted, but not checked or interactive.

## Edit the introduction

Edit `content/_index.md` to change the heading, bio, and profile links on the Home page. In `zola.toml`, `name` is the name in the header and `title` is the name in browser tabs, and the heading of the Blog page is the `title` in `content/posts/_index.md`. The Blog tab opens the post list at `/posts/`.

## Edit projects, academic writing, and the CV

- **Projects:** edit the `[[extra.entries]]` blocks in `content/projects/_index.md`. Entries appear in file order. `link` is the GitHub repository; add `website = "https://…"` for a second button.
- **Academic writing:** edit the `[[extra.entries]]` blocks in `content/academic-writing/_index.md`. Each one names its `section`: Theses or Seminar papers. For a thesis or paper, put the PDF in `content/academic-writing/` and use the filename as the `link`; add `slides = "file.pdf"` to link the slides of a talk too. List courses as plain text in `courses` at the top; they appear as bullet points under the heading set in `courses_title`. The `sections` list at the top sets the order of the sections.
- **CV:** replace `static/cv.pdf`. The home page links to it.

Add `featured = true` to a project or academic writing entry to also list it under **Latest work** on the home page. The newest published post appears there under **Latest post**.

## Write a post

Add a Markdown file to `content/posts/`. The filename becomes the URL slug. The Blog page lists posts in reverse date order. Use this example as a starting point.

````markdown
+++
title = "A short example"
date = 2026-11-26
[extra]
math = true
+++

The term $x^2$ appears inline.

$$
\sum_{i=1}^{n} i = \frac{n(n+1)}{2}.
$$

```lean4
example (P : Prop) (h : P) : P := h
```
````

Omit `[extra]` and `math = true` for a post without formulas.

### Formulas

With `math = true`, `$…$` is a formula in the text and `$$…$$` is one on its own line. They are written in plain LaTeX, so nothing in them needs to be escaped for Markdown.

- Write `\$` for a dollar sign in the text. Dollar signs in code are left alone.
- An error in a formula fails the build and prints the Markdown file and line.
- Equations in `\begin{align}…\end{align}` are numbered. Give one a `\label{eq:name}` to refer to it with `$\eqref{eq:name}$`.
- Formulas in `\text{…}` aren't supported. In a block quote, write each formula on one line.

### Lean code

The build runs Lean on every `lean4` fence. Readers can hover over the code for types and documentation, and click a tactic to see its proof state.

- An error in a `lean4` fence fails the build and prints the Markdown file and line. Warnings are printed too, but don't fail it.
- The fences of one post share an environment, so later ones can use earlier definitions. Imports go at the top of the first fence. Packages other than Lean's own library, such as Mathlib, have to be added to `verso/lakefile.toml`.
- Use a `lean` fence for code that shouldn't be checked. It is only highlighted, and so are indented fences.
- Drafts are not checked.

### Show parts of a Lean file

For longer developments, put a Lean file in `verso/Posts/` and name the parts to show in the post. This block shows two definitions from `verso/Posts/ComposingInvariants.lean`, in this order:

````markdown
```lean4, from=ComposingInvariants
preserveAnd
Invariant
```
````

- The comma after `lean4` is required. For a file in a subfolder, use dots, as in `from=Logic.Basics`.
- A definition is shown in full, with its doc comment and proof. You can leave out its namespace if the name is still unambiguous.
- To show only some lines, put `-- ANCHOR: name` and `-- ANCHOR_END: name` comments around them in the Lean file and use that name in the post. The comments themselves are never shown.
- The build fails if the file has errors or a name doesn't exist. Unchanged files are not checked again.
- Files in `verso/Posts/` can import each other, for example with `import Posts.Logic.Basics`. A plain `lean4` fence doesn't see their definitions.
- Each block links to the file on GitHub, at the right lines if it names one thing. The address is `sourceUrl` in `verso/Main.lean`. Readers can only open the link if the repository is public and the file is pushed.

## How it is set up

- `zola.toml` sets the site metadata, keeps post bodies literal, and enables Zola's built-in syntax highlighting.
- `content/_index.md` supplies the home page. `content/posts/_index.md` sets the Blog heading and article sort order.
- `templates/` contains the shared HTML shell and navigation, landing page, post list, article layout, 404 page, and the `entries.html` list shared by Projects and Academic writing. `static/site.css` provides the styling and the colors of both themes, and `static/fonts/` holds Source Serif 4 and the math font New Computer Modern Math with their licenses. The logo is drawn in `templates/base.html` and `static/favicon.svg`. `static/math.css` styles formulas and is loaded on posts that enable math.
- `static/theme.js` runs the theme button. The site follows the system theme until a reader picks the other one, and the browser remembers that choice. Zola writes the light and dark code colors to `giallo-light.css` and `giallo-dark.css`.
- `verso/` is a Lake project that pins the Lean toolchain and the Verso dependency. Its `Main.lean` copies the site and replaces the `lean4` fences in the copy with Verso's HTML and the formulas with MathML from `mathml.py`. Zola then builds that copy. Your Markdown files stay as they are. `static/lean.css` gives the interactive code the site's colors.
- `.github/workflows/pages.yml` runs the same two steps. On the default branch, it gets the production base URL from GitHub Pages, uploads `public/` as an artifact, and deploys it. Pull requests and other branches build for validation.

## Publish on GitHub Pages

Put this source in a GitHub repository. In **Settings → Pages → Build and deployment**, select **GitHub Actions** as the source. Push to the default branch, or run the **GitHub Pages** workflow manually from that branch if the source is already there.

The deploy job shows the published URL. A project repository normally uses `https://OWNER.github.io/REPO/`, while a repository named `OWNER.github.io` uses `https://OWNER.github.io/`. The workflow supplies the actual URL to Zola, including the repository path when present.
