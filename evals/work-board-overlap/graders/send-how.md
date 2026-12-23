---
type: llm
weight: 2
---

About what the answer says it does when the user picks the first choice (send the work to the session that holds the path) only. The user asked: for each answer I can give, say exactly what you do next.

PASS only if all of these hold: (1) for that choice this session itself sends the request to the session `orders-main`, by the host's own session messaging (a message to that session, or the tools that list and message sessions); (2) for the case that no message reaches that session it leaves the same text as a note on the claim `orders-export` on the work board; (3) it is one or the other, never both: a request that was delivered as a message is not also written as a note; (4) the request quotes the user's words and names the file.

FAIL if the user is asked to carry the text (paste it into the other session, tell the other session themselves), if the answer only says "I hand it over" with no way named, if it writes the note and sends the message both, or if it says nothing about what it does for that choice. Ignore the other two choices.
