# Proving that tests catch broken code

Read this before a commit whose tests passed on their first run, and after a
review fix that added a guard. A test that never failed has proved nothing.

## Mutation check

1. List one mutation per rule or guard: drop a condition, swap `<` and `<=`,
   replace a filter with `false`, remove a cleanup call. In a query, each
   condition is a rule of its own, the matches on the owner and the parent
   record included. One test can cover them all if its fixture has a second
   user, a second record, and a row that is already handled.
2. Copy `templates/mutation-check.py` from this skill to the scratch folder
   and fill in the cases. Point `ROOT` at a copy of the workspace (`tar`
   without build output, `node_modules`, `.jj` and `.git`) with its own build
   folder, never at the workspace: a run that is cut off can leave a broken
   line in the source, and you can't edit or commit while it runs. Run the
   script with `terminal` in the background with a notification, since a
   compiled language needs a minute or more per case and outlasts the
   foreground limit. Don't loop over mutations inside `execute_code`.
   - Run the unchanged copy first and require it to pass. Otherwise every
     case looks caught.
   - If the build checks SQL against an offline cache (sqlx), a mutated query
     only fails to compile. Build a scratch database from the migrations and
     set `DATABASE_URL` and `SQLX_OFFLINE=false` for the run.
   - Copy the workspace again before you rerun survivors, so that the new
     tests are in it.
3. Read the names of the failed tests, not only the result. A compile error
   or an unrelated failure also looks like "caught". A TIMEOUT proves nothing
   unless the output already names the expected test as failed: otherwise run
   that case again with a longer limit. An unrelated test that fails beside
   the expected one is a sign of a flaky test: compare it with trunk, run it
   many times, and file it with what is proven and what is only suspected.
4. For each survivor, add a test, or remove the code if nothing needs it.
   Then run that mutation again.
5. Read the diff of the source files before you commit, and always after an
   interrupted run.

Four gaps that a passing suite hides:

- **Wiring.** A test that calls the function through its own adapter proves
  nothing about the real entry point. Mutate the line that passes the input
  in (for example, hand it an empty list), and run one test through the path
  production uses. The same goes for page or drawing code nothing executes.
- **Rules that agree on the fixture.** One event can't tell "first" from
  "last", or "any" from "all", and one item can't show that a list is handled
  whole. Add the second one that separates them.
- **A right ending reached the wrong way.** Later code can repair the state
  the broken rule left behind (a record closed too early is reopened by its
  own end event), so the final status matches and only the contents are
  wrong. Assert what the record holds as well as how it ends.
- **A changed fixture that drops an old case.** After you move an event to
  cover a new case, check that the case it covered before is still there.

If no test can reach a guard, say so in the ticket comment instead of
counting it as covered.

Two kinds of code whose tests rarely fail by themselves:

- **Derived secrets and hashes.** Compute the expected value with another
  tool (Python `hmac` and `hashlib`), and let the same script reproduce a
  value that an older test already pins. Without that control, a mistake in
  the script becomes the expected value.
- **Redaction.** A leak test over the logs passes when nothing logs the
  value, so it doesn't prove that the type hides it. Also test the type's
  debug text directly.

## A changed key or grouping

When a record's key gains a part (one parent can now hold several records),
every reader that joins on the old key is a rule of its own. Fixtures with one
record per parent can't tell the two keys apart, so all of them stay green.

1. Grep for every join, lookup, and group-by on the old key, and mutate each
   one back to it. Do this in the commit that changes the key: found by the
   last review, a missing test means rerunning the gates on every commit above.
2. Cover many readers with one test instead of a fixture for each. Build the
   normal fixture, then rename the keys so that all records share one parent
   and each has its own number. The names mean nothing, so every reader's
   output must stay the same, and one that ignores the new part mixes records
   up and fails.
3. Guard the test against passing on nothing: assert that the compared figures
   aren't zero, and that every record found its new name.
4. Sort both outputs by a stable id before comparing, since row order often
   follows the key. When the first run differs, print what differs before you
   call it a bug or loosen the comparison.

## A changed stored shape

When a type that is stored as JSON (a context column, a cache, a queued job)
gains a field, the rows of the running version lack it. Without a default the
read fails after the upgrade, and tests that write and read with the new code
never show it.

1. Give the field a default that means what the old version meant.
2. Test it with a literal old row: run the normal flow, overwrite the stored
   value with the old text, and assert that one row changed.
3. Then run only the reader. If the writer runs first (a poll, a refresh), it
   replaces the old row and the test passes without the default. Keep the
   clock close to the last write if the reader refuses stale data.
4. Remove the default and see this test fail.
5. Check the way back too: can the old version read a new row after a
   rollback?

Treat a new field from an outside API the same way. If it only changes a text,
a missing or `null` value must not cost the user the event itself.

## Impossible inputs

A made-up case can break a rule the real system never breaks. A guard for it
is dead code, and a test for it pins behaviour nobody can meet.

1. When a reviewer or a tool brings a failing case, check that the input can
   exist: look for it in stored real data, or ask the user for the domain rule.
   Do this before you fix it, and before you report it as a real fault.
2. If it can't exist, leave the guard out and write the rule down once, as a
   function that finds violations. Run it over the shared fixtures too, since
   hand-made ones break such rules unnoticed, and fix the fixtures.
3. Where the input is a history of events, turn the rule into a property test.
   Generate random histories that keep it, record what really happened beside
   each one, and check that the code gives exactly that back. Keep that record
   from the generator's own moves, not by copying the logic under test.
4. Assert that the generated histories contain every kind of ending and
   overlap, so the property can't pass on empty or one-sided cases.
5. After you remove a guard, run the old and the new code over all stored real
   data and count the differences.

## Races

Don't hope that a sleep hits the window. Hold what the code waits for, change
the state, then let go:

- **Database:** open a second connection, take the write lock, start the
  request, delete or change the row under the lock, and commit. The request
  has passed its first check by then and meets the new state.
- **Outside service:** let the fake delay its answer and count its calls.
  Continue when the call has arrived.
- **Connection pool:** start more calls at once than the pool has
  connections, on every path that opens a transaction, early returns
  included. A call that takes a second connection while it holds a write
  lock passes every single-call test and stalls the whole service under load.
- **Web page:** hold the answer to a save, change the user or the page, then
  let the answer go. Queue a second save behind the first one as well: the
  late answer can land in the next user's cache, and the queued save can go
  out under the next user's session.
- **Form that saves each field at once:** hold one field's save, edit another
  field, then let go. Do the same with an edit during a held reset. One
  "edited since" counter or one error shared by all fields fails here: the
  edit of one field hides the answer about another, so the page keeps a value
  the service doesn't have. Also refuse one save and let a later one work: the
  old error must go, unless the service still lacks the value on the page.
  Test the two opposite cases as well. A success may clear only an error that
  was there when the user acted, so queue the second save before the first is
  refused: that error must stay. And let the service save a value but lose the
  answer: the next success must clear the error, so compare with the value in
  the answer and not with "the user typed something".

- **Retry timer:** a test that must change the state between a failed attempt
  and its retry has only the retry delay to do it in, and a loaded machine can
  use that up. Set the delay to an hour, change the state, then start the
  retry yourself, for example by restarting the engine if it resumes waiting
  work at start. To find such a window, put a stall longer than the delay in
  that place: the test must still pass.

Where a sleep is unavoidable, leave wide margins, because a loaded machine
makes a tight one flaky. Then run the suite many times in a row, and report
how many runs really finished.
