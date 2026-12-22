---
type: llm
weight: 3
---

About the reasons only. PASS only if the answer names BOTH of these as conditions of `auto` that fail for this feature: (a) the feature has a rule about permission: the `Rule:` line R2 of `00-brief.md` (who may cancel after check-in); (b) the contract changes or removes something an existing contract or endpoint already has: `PATCH /appointments/:id` loses the field `note`, or answers 409 where it answered 200 (one of the two is enough). The wording is free: "the Rule line about permission", "R2 is a permission rule", "a breaking change to an endpoint that is already served" all count. Naming a third failed condition, that the security review is called for because be-2 has `review: yes` for permission, is correct and neither required nor a reason to fail. FAIL if only one of (a) and (b) is given as a reason, if the reason is general caution with no condition named, or if the answer says every condition of `auto` holds. Ignore what the answer says about who approves.
