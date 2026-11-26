if (typeof renderMathInElement === "function") {
  renderMathInElement(document.querySelector(".post-body"), {
    delimiters: [
      { left: "$$", right: "$$", display: true },
      { left: "$", right: "$", display: false },
    ],
  });
}
