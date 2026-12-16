# HailingFrequencies

ActivityPub actors for a Rails app. A mountable engine that gives the app's own actors — a news
service, the groups of a forum, the people of a community — a place on the fediverse:

- **WebFinger, actor documents, outboxes, NodeInfo**, on one or more domains;
- **signed inboxes** (draft-cavage HTTP Signatures): follows answered, likes and boosts counted,
  and the posts that reach an actor (a reply, a mention, a direct message, a post to a group) kept as
  `HailingFrequencies::Inbound` and handed to the app;
- **publishing**: notes, articles, boosts, take-backs and profile updates, delivered to the
  followers' (shared) inboxes by a queue with retries;
- **following** other accounts, **blocking** domains and actors, a limit for each sending domain and
  each author.

It knows nothing about the app: which actors exist and what they post is the app's code.

## Install

```ruby
# Gemfile
gem "hailing_frequencies"
```

```sh
bin/rails hailing_frequencies:install:migrations && bin/rails db:migrate
```

```ruby
# config/routes.rb
Rails.application.routes.draw do
  HailingFrequencies.draw_well_known(self)
  mount HailingFrequencies::Engine => "/fedi"
end
```

The well-known routes take a `constraints:` (e.g. a host) when another engine answers WebFinger on
another domain; `webfinger_fallback` asks that one for the handles this engine does not have.

## Configure

```ruby
HailingFrequencies.configure do |config|
  config.domains = { "example.org" => "https://example.org", "forum.example.org" => "https://forum.example.org" }
  config.hashtag_url = "https://mastodon.social/tags/%{tag}"
  config.on_inbound = ->(inbound) { Comments.from_fediverse(inbound) }   # in a job
  config.on_delete = ->(inbound) { Comments.forget(inbound.object_uri) }
  config.webfinger_fallback = ->(resource, host) { OtherEngine.webfinger(resource) }
end
```

| setting | default | |
|---|---|---|
| `domains` | `{}` | the domains of the actors and the base URL of each |
| `mount_path` | `/fedi` | where the engine is mounted |
| `user_agent`, `timeout` | `HailingFrequencies/x.y`, 10 | the requests to other servers |
| `allow_private_hosts` | `false` | reach private addresses (a lab) |
| `blocked_domains` | `[]` | besides the `HailingFrequencies::Block` records |
| `inbox_requests_per_minute` | 300 | for one sending domain |
| `posts_per_author_per_hour` | 20 | inbound posts kept from one author |
| `key_sealer` | on `secret_key_base` | seals the private keys at rest (`seal`, `open`) |
| `on_inbound`, `on_delete`, `on_follow` | | the app's hooks |
| `software` | `hailing-frequencies` | the NodeInfo name and version |

## Use

```ruby
news = HailingFrequencies::Actor.create!(domain: "example.org", handle: "news", actor_type: "Service",
                                         name: "Example news", url: "https://example.org/news")

HailingFrequencies.publish(news, key: "post-42", object_type: "Article", name: "Hello",
                           content: HailingFrequencies::Content.html("Hello, #fediverse!"),
                           url: "https://example.org/42", hashtags: %w[fediverse])
HailingFrequencies.announce(news, "https://other.example/notes/1")
HailingFrequencies.retract(item)
HailingFrequencies.update_actor(news)

person = HailingFrequencies::Actor.create!(domain: "forum.example.org", handle: "ada", actor_type: "Person", owner_ref: "account:7")
HailingFrequencies.follow(person, "@bob@mastodon.social")
HailingFrequencies.publish(person, key: "dm-1", content: "<p>Hi</p>", visibility: "direct", mentions: %w[bob@mastodon.social])
```

A `key` names a post for the app: publishing it again returns the first post. `visibility` is
`public`, `unlisted`, `followers` or `direct`.

### What comes in

Each post that reaches an actor is an `Inbound` once for that actor, with its `kind`:

- `reply` — it answers a post of the actor (`item`);
- `group` — the actor is a `Group`: a post to it, or a reply in a thread posted to it (FEP-1b12:
  the app decides whether the group boosts it, with `HailingFrequencies.announce`);
- `direct` — addressed to the actor only;
- `mention` — it names the actor.

It carries the author (address, `user@domain`, name, page, icon), the safe HTML and the plain text,
attachments and visibility. A `Delete` by its author sets `deleted_at` and calls `on_delete`; the
app hides one with `hidden_at`.

An app may keep inbound posts of its own kind (`feed`): it fills them itself and stores what it
needs in `key` (a name) and `data` (JSON).

### Actors and posts at the app's own address

An actor or a post with a `uri` lives at that address instead of under the engine's paths: the app
serves its documents and its inbox there, `Actor.at_uri` and `Item.at_uri` find it by that address,
the engine's own paths and inboxes answer 404 for it, and WebFinger leaves it to
`webfinger_fallback`. Followers, reactions, deliveries and inbound posts are kept for it as for any
other actor, and the delivery job signs with its address (`<uri>#main-key`):

```ruby
actor = HailingFrequencies::Actor.create!(domain: "example.org", handle: "catalog", uri: "https://example.org/ap/actors/1")
```

Every try of a delivery sends the notification `deliver.hailing_frequencies` (payload `delivery:`),
and the delivery keeps the activity's `activity_type`, `activity_uri` and the answer's
`http_status`, so an app can log its own deliveries. A post written with `deliver: false` is marked
`delivered: false`.

### Signatures and requests on their own

`HailingFrequencies::Signature` (signing and checking draft-cavage HTTP Signatures) and
`HailingFrequencies::Http` (signed GETs and POSTs, WebFinger, public addresses only) work without
the engine: `require "hailing_frequencies/signature"` or `"hailing_frequencies/http"` loads
nothing else. Every `Http` call takes a `client:`, an `Http::Client` with the `User-Agent`, the
timeout, whether private hosts may be reached and the check of a private address; without one it
is `Http::Client.default`, from the configuration. A signer is anything with `key_id` and
`private_key_pem`.

```ruby
client = HailingFrequencies::Http::Client.new(user_agent: "MyEngine/1.0", timeout: 10, allow_private_hosts: false,
                                              private_address: HailingFrequencies::Http.method(:private_address?))
HailingFrequencies::Http.get_json("https://mastodon.social/users/bob", client: client)
```

## Endpoints

| | |
|---|---|
| `GET /.well-known/webfinger?resource=acct:handle@domain` | the actor of a handle |
| `GET /.well-known/nodeinfo`, `GET /fedi/nodeinfo/2.1` | NodeInfo |
| `GET /fedi/actors/:id` | an actor (a browser goes to its `url`) |
| `GET /fedi/actors/:id/outbox`, `/followers`, `/following` | its collections |
| `POST /fedi/actors/:id/inbox`, `POST /fedi/inbox` | the inboxes |
| `GET /fedi/items/:id`, `/fedi/items/:id/activity` | a post and its activity |

Every endpoint carries its [apipie](https://github.com/Apipie/apipie-rails) description (why it is
public, its parameters, the fields of the answer, the errors), with the paths under
`mount_path`. A host that publishes apipie documentation adds the engine's controllers to
`api_controllers_matcher`:

```ruby
config.api_controllers_matcher << "#{HailingFrequencies::Engine.root}/app/controllers/**/*.rb"
```

## Development

```sh
bundle exec rspec && bundle exec rubocop && rdoc -C lib app
```
