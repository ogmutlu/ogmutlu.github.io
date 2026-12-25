+++
title = "Projects"
template = "entries.html"

# `link` gets a GitHub button. `website` is optional and adds a second button.
# Entries with `featured = true` also appear on the home page.
[[extra.entries]]
title = "CPSLib"
link = "https://github.com/ogmutlu/cpslib"
website = "https://ogmutlu.github.io/cpslib/"
details = "Master’s thesis, in progress · Lean 4"
description = "Verifying cyber-physical systems in Lean. Systems that combine discrete control with continuous motion are written as ordinary Lean programs and proved safe. The case studies include aircraft collision avoidance, train control, and obstacle avoidance for robots."
featured = true

[[extra.entries]]
title = "verleank"
link = "https://github.com/ogmutlu/verleank"
details = "Lean 4, Python, Rust"
description = "An experimental toolchain for verified code written by AI agents. You write a specification in Python, Lean, or Rust. Python specifications use a minimal, type-checked subset of the language that verleank transpiles to Lean, and Rust is translated to Lean with Aeneas. A coding agent then writes and proves an implementation, property-based tests catch mistakes early, and a sandboxed audit checks the result. For Rust implementations, the agent can also prove a bound on the worst-case time complexity. Verified Lean or Rust code can be compiled into a module for Python, and property-based tests check the compiled module against the specification too."
featured = true

[[extra.entries]]
title = "On the Computational Complexity of Doors, in Lean"
link = "https://github.com/ogmutlu/bachelors_thesis"
details = "Lean 4"
description = "An AI-assisted formalization of my bachelor’s thesis, with proofs that door puzzles are complete for NP, PSPACE, and ∃ℝ. It also answers some questions the thesis left open, for example that finding a path through doors is NP-complete even if you can only pull them open."

[[extra.entries]]
title = "Contributions to Delphyne"
link = "https://github.com/ogmutlu/delphyne/tree/main/examples/logic_puzzle"
details = "Research assistant work · Python, Z3, LLMs"
description = "An LLM pipeline that translates natural language constraints into first-order logic and uses Z3 to check whether a conclusion follows from them. If it doesn’t, Z3’s counterexample goes back to the model, which can then correct its translation. On 134 problems from the FOLIO benchmark, the best strategy answers 87.8% correctly, compared with 81.6% when the same model is asked directly. The pipeline is built with Delphyne, a framework for LLM applications, to which I also added support for OpenAI’s Responses API."

[[extra.entries]]
title = "Formalization of Erdős–Ko–Rado Theorem"
link = "https://github.com/ogmutlu/erdos_ko_rado"
details = "Isabelle/HOL"
description = "A formal proof of how large a family of k-element sets can be if every two of them share an element. As far as I know, it’s the first formalization of this theorem in Isabelle. It follows Katona’s argument with circular permutations. Joint project."

[[extra.entries]]
title = "C0 Compiler"
link = "https://github.com/ogmutlu/C0_compiler"
details = "Java, C, Assembly"
description = "A compiler for a subset of C0, a small and safe variant of C, that generates x86-64 assembly. It supports functions, pointers, arrays, and structs, and uses an SSA-based intermediate representation with graph-coloring register allocation. I built it in the Compiler Design course at KIT, based on the provided starter code, and extended it later."

[[extra.entries]]
title = "Path Counter"
link = "https://github.com/ogmutlu/path_counter"
details = "Python, C"
description = "Counts the paths between two nodes in a graph and compares different ways of doing it. Joint project from the Fine-Grained Algorithm Design course at KIT: I wrote the frontier search in Python, the dynamic programming over the edges of tree decompositions, and the benchmarks. I also proved that path counting is fixed-parameter tractable (FPT) with respect to treewidth. Our fastest solver is a frontier search in C, written by my teammate."

[[extra.entries]]
title = "Contribution to Mallob"
link = "https://github.com/ogmutlu/mallob/tree/inccheck_cbmc/src/app/cbmc"
details = "Research assistant work · C++"
description = "An integration of CBMC, a bounded model checker for C programs, into Mallob, a distributed platform for SAT solving. CBMC turns the question of whether a program has a bug into SAT formulas, and Mallob solves them in parallel. The integration can also check several loop bounds at the same time and takes the first conclusive answer. I built it as a student research assistant in the Scalable Automated Reasoning group at KIT."

[[extra.entries]]
title = "Hyperforest"
link = "https://github.com/ogmutlu/hyperforest"
website = "https://ogmutlu.github.io/hyperforest/"
details = "Rust, TypeScript"
description = "An app for planning goals and tracking focused work. Everything is organized in trees that can link to each other, which is why it’s called a forest. A node can be a goal, a deadline with a countdown, a habit, a reading with its progress, or a loose thought, and buckets group nodes that belong together. Nodes can have Markdown notes, and a built-in timer adds up the focus time of each node and everything below it. The data stays on your device, and the same Rust core runs in the browser and in a desktop app for Linux."

+++

Things I’ve built or proved.
