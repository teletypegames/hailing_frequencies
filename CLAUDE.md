# CLAUDE.md

HailingFrequencies: a generic Rails engine gem that gives an app's own actors a
place on the fediverse (ActivityPub). `README.md` is the user guide; the API
reference is the RDoc published to
https://wiki.teletypegames.org/rdoc/hailing_frequencies/latest/ on every
`hailing_frequencies-vX.Y.Z` tag.

- **Generic only.** Nothing here knows about Teletype Games: no TTG address,
  actor, board or page. The host (`apps/api`) makes the actors and says what
  they post.
- Tables carry the `hf_` prefix; a change of the schema is a new migration in
  `db/migrate`, never an edit of an old one.
- **RDoc above every definition** (100%, CI gate: `rdoc -C lib app`), RDoc
  markup, no comments in method bodies (the teletypegames rule).
- Errors are `HailingFrequencies::Error` subclasses; nothing rescues
  `StandardError`.
- Every change raises `lib/hailing_frequencies/version.rb`
  (`script/warp_engine_version_check.rb --gem hailing_frequencies`).
- Check before committing:

    bundle exec rspec && bundle exec rubocop && rdoc -C lib app
