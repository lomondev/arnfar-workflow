# Plan notes: supplier-note

- be-2 is its own task because the entity, the repository and the DTO are used by two slices (be-3 and be-4).
- be-3 and be-4 are not merged: be-3 has `review: yes`.
- The repo checks permissions in the controller (`SupplierController.list`); the new controller does the same.
