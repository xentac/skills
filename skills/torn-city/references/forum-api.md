# Forum endpoints: how paging and search behave

Measured against the live v2 API on 2026-12-30 with a public key, and compared
with spec 6.28.0. Where the two differ, this page says so. Torn has changed
this area before, so test again before relying on an edge case.

## Thread lists

`/forum/threads` and `/forum/{categoryIds}/threads` return up to 100 rows. Each
row has a `first_post_time`, which never changes, and a `last_post_time`, which
moves with each reply. The API uses both:

- `from` and `to` select threads by `first_post_time`. Both ends are included.
  The spec says that `from` is not.
- The matches are sorted by `last_post_time`, then cut to 100 rows. A thread
  without replies has a `last_post_time` of 0, and sorts by its first post.
- The `next` and `prev` links in `_metadata` put the `last_post_time` of the
  final row into `from` or `to`. The filter then reads it as a
  `first_post_time`, so **following the links skips and repeats threads**.

This model predicted all 17 saved pages of one category exactly.

Consequences:

- A walk along the links doesn't give a complete list.
- A page with fewer than 100 rows holds every match for its filter.
- New replies on old threads can't be selected by time. Without `from` and
  `to`, a list shows the 100 most recently active threads.
- `from` and `to` work together on `/forum/{categoryIds}/threads`, with both ends
  included.

## Posts in a thread

`/forum/{threadId}/posts` returns 20 posts. A higher `limit` does nothing.

- Without `from` and `to`, posts come oldest first. `offset` counts posts, not
  pages, and works with `sort`.
- `from` and `to` both include their ends. `offset` is ignored when either is
  set.
- `from` without `sort` returns the **newest** 20 posts since that time, not
  the next 20. Add `sort=ASC` to read forward. The links on these pages repeat
  one post.
- `posts` on a thread counts replies, so the thread holds one post more. This held
  on 2,998 of 3,000 random pages. The other two had new replies.
- `offset` is a position, so a deleted post should move all later posts of its
  thread. This follows from the counting and was not observed directly.
- `/forum/{threadId}?selections=thread,posts` returns the thread and its first
  20 posts in one request.
- `striptags` is true by default. Set it to `false` to keep links and images.

### Link to one post

```text
https://www.torn.com/forums.php#/p=threads&f=<category>&t=<thread>&b=0&a=0&start=<start>&to=<post>
```

`start` is the position of the post in its thread, rounded down to a multiple of
20, and `to` is the post ID. Compared on 2026-12-31 with links that players had
pasted into posts: all 1,650 with a known target named the right thread, and
1,227 of the 1,235 with a `start` followed this rule.

An unknown thread ID returns error 6. The oldest public thread is from June
2014.

## Search

`/forum/search` matches the start of a word and returns the newest posts first.
`mechanic` finds "mechanics", but `mechanics` doesn't find posts that only say
"mechanic". In the one word tested, `=mechanic` returned the same page as
`mechanic`.
