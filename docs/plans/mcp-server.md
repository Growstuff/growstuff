# An MCP endpoint for members' AI assistants

Date: 2027-01-01

Status: the endpoint was merged on 1 January 2027 ([#5704](https://github.com/Growstuff/growstuff/pull/5704)), and
signing in with OAuth was added after it.

## Aim

Let a member's AI assistant record things in Growstuff for them, such as seeds they bought or jobs to do, and work
through their to-do list: check what needs doing, mark jobs done and reschedule them.

## What MCP is, next to our API

MCP (Model Context Protocol) is a standard way for an AI assistant to use an app. It is a small layer on top of
ordinary HTTP:

- One URL, `/mcp`. Every request is a JSON-RPC message sent by POST.
- The assistant first asks for the list of tools (`tools/list`). Each tool has a name, a plain description and a JSON
  schema for its arguments. The descriptions are written for the AI to read, so they matter more than API docs do.
- It then calls a tool by name (`tools/call`) with JSON arguments, and gets back text (here, JSON) or an error message
  it can read and act on.

So compared with a REST API: fewer, task-shaped operations instead of resources, errors worded for the reader rather
than status codes, and discovery built into the protocol.

## Where it runs and what it costs

Inside the Growstuff Rails app, mounted at `/mcp`, using the official Ruby SDK (the `mcp` gem). It is stateless: each
POST stands alone, so any web process can answer it and nothing is stored between requests. There is no new service,
server or bill. Load is what a member's assistant makes, much like an API client. Each token can make 60 calls a minute,
to keep one busy assistant from taking up the site. The limit is for each token rather than each IP address because
members using the same commercial assistant can share its addresses.

The AI itself runs wherever the member chooses (their own computer, an open model, or a commercial assistant).
Growstuff runs no AI.

## Tools

| Tool | What it does |
|---|---|
| `find_crops` | Search crops by name, to get a crop id |
| `list_gardens` | The member's active gardens |
| `list_plantings` | What is growing in the member's gardens and those they share, optionally in one garden |
| `list_jobs` | The member's open jobs, soonest due first; can include finished jobs or only those due by a date |
| `add_job` | Add a job, optionally in a garden and about a crop, planting or seed |
| `update_job` | Mark a job done, reschedule it, clear its due date, or change its name or description |
| `list_seeds` | The member's seed packets that aren't used up |
| `add_seed` | Record a seed packet: crop, variety, quantity, sow-by date, where it came from, brand |
| `add_harvest` | Record a harvest, from a planting or of a crop: when, which part of the plant, how many and what it weighed |
| `add_observation` | Add a note (an observation) about a planting: what was seen, and when |
| `finish_planting` | Mark a planting as finished on a day |

The `list_` tools give 100 records at a time, and say when there is another page. Every tool refuses arguments it
doesn't list, and says which.

Every write goes through the v1 API's Graphiti resources (`GrowstuffMcp::Tool#create` and `#update`), so the same
ownership and permission checks apply: an assistant can only do what the member could do with their API token.

`add_seed` needs variety, brand and source, so the v1 API's seed resource now reads and writes those too. In the same way,
its harvest resource now takes a quantity and a plant part for `add_harvest`, and updates harvest predictions.
Saving a planting through the API now updates how long its crop usually grows for, as on the website. Observations have a
resource for `add_observation` to use, but no endpoint in the v1 API.

## Signing in

Admins can't use the endpoint at all, however they sign in. An admin can change much more than their own records, which
is too much to hand to an assistant. An admin who wants to use one needs a separate, ordinary account.

### With OAuth (#591)

The member gives their assistant the endpoint's address. Claude Code, for example:

```
claude mcp add --transport http growstuff https://www.growstuff.org/mcp
```

The assistant opens Growstuff in their browser, where they sign in as usual and are asked whether to connect it. They
can disconnect it in the Apps tab of their settings, without affecting anything else.

Doorkeeper provides this, inside the app (`config/initializers/doorkeeper.rb`):

- Two scopes: `mcp:read` to look things up, and `mcp:write` to change them. They only work on the MCP endpoint, not
  the v1 API, so an assistant can do only what the tools do.
- Nobody registers an assistant with us first. It is known by the https address of a document that describes it (a
  Client ID Metadata Document), which Doorkeeper fetches when a member connects it. The member is shown that address's
  site, as the name in the document could say anything.
- We don't offer the older way, Dynamic Client Registration. It would let anyone add records to our database, and the
  MCP specification has deprecated it. Assistants that only know that way can use the API token.
- PKCE is required. Access tokens last an hour, refresh tokens are replaced each time they are used, and both are kept
  as digests.
- A ban or a deleted account ends every connection.

Claude Code and Claude's web app both publish a document that works with this, checked on 1 January 2027. We haven't
checked other assistants.

Ended and replaced tokens stay in the database until `rake doorkeeper:db:cleanup` removes them, so it should run now and
then.

### With the member's API token

For assistants that can't use OAuth but let you set a header. The member creates an API token on their account page, as
for the v1 API, and gives it to the assistant as an `Authorization: Bearer <token>` header.

An API token can do anything the API can on the member's account. Each member has only one, so a new one for an
assistant stops the old one working, and deleting it disconnects everything that uses it.

### Later

- The v1 API doesn't take OAuth tokens. The Android app would need it to, with scopes of its own.

## Questions still open

- Should changes made through MCP be marked on the record, such as "added by an assistant"?
- Would members want narrower scopes, such as jobs only?
