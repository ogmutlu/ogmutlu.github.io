+++
title = "Academic writing"
template = "entries.html"

# Each entry names one of these sections. A section without entries is not shown.
[extra]
sections = ["Theses", "Seminar papers"]

# Shown as bullet points below the sections, and hidden while the list is empty.
# Markdown links work, e.g. "Course name, [project](https://example.com)".
courses_title = "Graduate courses I attended"
courses = [
  "Formal Systems",
  "Logical Foundations of Cyber-Physical Systems",
  "Compiler Design",
  "Constructive Logic",
  "Type Systems and Program Analysis",
  "Interactive Theorem Proving",
  "Practical SAT Solving",
  "Machine Learning",
  "Deep Learning",
  "IT Security",
  "Software Engineering",
  "Computer Architecture",
  "Fine-grained Algorithm Design and Engineering",
  "Complexity Theory",
  "Parameterized Algorithms",
  "Graph Theory",
  "Combinatorics",
]

# Put each PDF in this folder and use its filename as the link. Entries can also go without a link.
# `slides` is optional and adds a second link for the slides of a talk.
# Entries with `featured = true` also appear on the home page.
[[extra.entries]]
section = "Theses"
title = "On the Computational Complexity of Doors"
link = "On_the_Computational_Complexity_of_Doors.pdf"
slides = "final_presentation_doors-6.pdf"
details = "Bachelor’s thesis, KIT, 2024"
description = """
Puzzles and games are widely studied in theoretical computer science in terms of their
computational complexity. In a similar vein, this thesis is devoted to studying the complexity
of some puzzle-like problems involving doors. We show that, depending on the variant, placing
doors so that they do not interfere with each other is in P, NP-complete, or ∃ℝ-complete, while
rearranging already placed doors is in P or PSPACE-complete. We also prove NP-completeness for
some versions of motion planning on a floor with doors and walls."""

[[extra.entries]]
section = "Seminar papers"
title = "Refinement Types"
link = "Refinement_Paper.pdf"
slides = "Refinement_Types.pdf"
details = "Type Systems and Static Program Analysis Seminar, 2026"
description = "An overview of type systems that attach logical conditions to ordinary types and let an SMT solver check them, from early refinements in ML to Liquid Haskell and refinement reflection."

[[extra.entries]]
section = "Seminar papers"
title = "On Chinese Room Argument and Nature of Computation"
link = "chinese_room.pdf"
details = "Term paper, Theoretical Philosophy I, 2024"
description = "Searle argues that running a program is never enough to understand anything. I discuss the main replies and argue that his argument works against purely behavioral tests of intelligence, but doesn’t rule out that computers could have minds."

[[extra.entries]]
section = "Seminar papers"
title = "A Seminar Report on the Paper “Causal Deep Learning”"
link = "Causal_Deep_Learning__Report.pdf"
details = "Interpretability and Causality in Machine Learning Seminar, 2023"
description = "Explains the framework by Berrevoets et al. for classifying machine learning methods that use causality, and discusses how well the authors’ claims about it hold up."
+++

