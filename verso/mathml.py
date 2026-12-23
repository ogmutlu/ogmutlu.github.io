# /// script
# requires-python = ">=3.10"
# dependencies = ["math-core==0.9.1"]
# ///
"""Converts LaTeX to MathML for Main.lean.

Each line of input is a JSON list with all formulas of one post, as pairs of the LaTeX and whether it
is a display formula. Converting them together makes references to numbered equations work.
"""

import json
import re
import sys

from math_core import LatexError, LatexToMathML

converter = LatexToMathML(fancy_error=False)


def convert(formulas):
    try:
        mathml = converter.convert_all([tuple(formula) for formula in formulas])
    except LatexError as error:
        # For example `input3:14: Unknown command "\foo".`
        index, offset, message = re.fullmatch(r"input(\d+):(\d+): (.*)", str(error), re.DOTALL).groups()
        return {"index": int(index), "offset": int(offset), "error": message}
    for index, formula in enumerate(mathml):
        if missing := re.search(r'href="#([^"]*)">\(\?\?\)', formula):
            return {"index": index, "offset": 0, "error": f"No equation has the label `{missing[1]}`."}
    return {"mathml": mathml}


for line in sys.stdin:
    print(json.dumps(convert(json.loads(line))), flush=True)
