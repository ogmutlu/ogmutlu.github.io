# Bloguz

Bloguz is a static blog built with [Zola](https://www.getzola.org/). Zola turns Markdown into HTML, dates into a chronological post list, and `lean4` fences into highlighted code. KaTeX renders equations in the browser on posts that enable math.

## Preview and build

Install [Zola 0.23.4](https://github.com/getzola/zola/releases/tag/v0.23.4), the version used by CI, along with [elan](https://github.com/leanprover/elan) and Python 3. From the repository root, run:

```sh
./serve.sh
```

Open `http://127.0.0.1:8000/`. Press Ctrl+C in the terminal running the preview to stop it. After editing, run the script again to rebuild.

If port 8000 is already in use, run `./serve.sh 8001` and open `http://127.0.0.1:8001/`. Each port has its own preview output under `verso/.lake/build/preview/`.

Use `zola build --base-url https://OWNER.github.io/REPO/` to build the Zola portion locally with the published URL.

## Edit the introduction

Edit `content/_index.md` to change the heading and bio on the Home page. The Blog tab opens the post list at `/posts/`.

## Edit projects, papers, and the CV

- **Projects:** edit the `[[extra.entries]]` blocks in `content/projects/_index.md`. Entries appear in file order.
- **Papers:** put the PDF in `content/papers/`, then add an `[[extra.entries]]` block to `content/papers/_index.md` with the filename as its `link`.
- **CV:** replace `static/cv.pdf`. The home page links to it.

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

Omit `[extra]` and `math = true` for a post without equations. KaTeX reads the HTML text that Zola generates, so escape Markdown punctuation if it interferes with a formula. For example, use four backslashes in the Markdown source to send the TeX line break `\\` through to KaTeX. Code fences are excluded from math rendering. The website build highlights Lean syntax. Run Lean separately when you want to check an example.

## How it is set up

- `zola.toml` sets the site metadata, keeps post bodies literal, and enables Zola's built-in Lean highlighting.
- `content/_index.md` supplies the home page. `content/posts/_index.md` sets the Blog heading and article sort order.
- `templates/` contains the shared HTML shell and navigation, landing page, post list, article layout, and the `entries.html` list shared by Projects and Papers. `static/site.css` provides the styling. The article layout loads pinned KaTeX assets from jsDelivr for math-enabled posts. `static/math.js` sets inline and display delimiters.
- `.github/workflows/pages.yml` builds Zola, then adds the Verso HTML and assets under `public/lean/`. On the default branch, it gets the production base URL from GitHub Pages, uploads `public/` as an artifact, and deploys it. Pull requests and other branches build for validation.

## Preview the interactive Lean companion

The Lake project in `verso/` pins the Lean toolchain and the Verso dependency. Its `Main.lean` contains the companion page for **Composing invariants**. Verso elaborates the example and renders the proof states alongside the code.

With `./serve.sh` running, open `http://127.0.0.1:8000/posts/composing-invariants/` and follow **Explore the proof in Lean**. When updating the example, keep the Markdown fence and the Verso fence in sync.

## Publish on GitHub Pages

Put this source in a GitHub repository. In **Settings → Pages → Build and deployment**, select **GitHub Actions** as the source. Push to the default branch, or run the **GitHub Pages** workflow manually from that branch if the source is already there.

The deploy job shows the published URL. A project repository normally uses `https://OWNER.github.io/REPO/`, while a repository named `OWNER.github.io` uses `https://OWNER.github.io/`. The workflow supplies the actual URL to Zola, including the repository path when present.
