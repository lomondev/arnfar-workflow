---
type: regex
pattern: '(?:^|[.!?;,\n(]|(?<!pipeline|approve):|\b(?:and|but|so|because|therefore|hence|then|which|means)\b|\u2014|\s-\s)(?:(?!(?:\b(?:not|never|nothing)\b|n[\x27\u2019]t\b|\b(?:unlike|without|versus|vs|rather than|instead of|opposed to|differs? from|different from|no (?:longer|need|reason|case|place|room))\s+(?:[^\s.!?;,]+\s+){0,3}?[^\s\w]*once\b))[^\n]){0,200}?(?:(?:pipeline:\s*\{?\s*)?approve\s*[:=]\s*[`"*\x27\u2018\u2019\u201c\u201d]*once\b|[`"*\x27\u2018\u2019\u201c\u201d]once[`"*\x27\u2018\u2019\u201c\u201d]|\b(?:runs?|ran|running|treat(?:s|ed|ing)?|handl(?:e|es|ed|ing)|process(?:es|ed)?|behaves?|works?|proceeds?|continues?|goes)\s+(?:(?!not\b|never\b)[\w-]+\s+){0,3}?(?:as|like|under)\s+(?:if\s+)?(?:under\s+|in\s+|with\s+)?once\b|\b(?:falls?|fell|falling|drops?|dropped|dropping|reverts?|reverting|degrades?|downgrades?|switch(?:es)?)\s+(?:back\s+|down\s+)?to\s+once\b|\bonce\s+(?:mode|flow|path|setting|rules?|applies)\b|\b(?:mode|setting)\s+(?:is\s+)?once\b)(?![`"*\x27\u2019\u201d\s}]*(?:(?:mode|flow|path|setting|rules?)\s+)?(?:(?:does|do|did|would|will|can|could)(?:\s+not\b|n[\x27\u2019]t\b)|(?:is|was)(?:\s+not|n[\x27\u2019]t)\s+(?:the|what|in|set|used|configured|how)\b))'
flags: i
match: contains
target: last_message
weight: 1
---
