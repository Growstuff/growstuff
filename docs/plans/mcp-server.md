# An MCP endpoint for members' AI assistants

Date: 2027-01-01

Status: a first version is on the `mcp-server` branch, for discussion. Whether Growstuff should offer this at all is
still an open question for the community.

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

The `list_` tools give 100 records at a time, and say when there is another page. Every tool refuses arguments it
doesn't list, and says which.

Every write goes through the v1 API's Graphiti resources (`GrowstuffMcp::Tool#create` and `#update`), so the same
ownership and permission checks apply: an assistant can only do what the member could do with their API token.

`add_seed` needs variety, brand and source, so the v1 API's seed resource now reads and writes those too. In the same way,
its harvest resource now takes a quantity and a plant part for `add_harvest`, and updates harvest predictions.

## Signing in

### Now: the member's API token

The member creates an API token on their account page, as for the v1 API, and gives it to their assistant as an
`Authorization: Bearer <token>` header. Claude Code, for example:

```
claude mcp add --transport http growstuff https://www.growstuff.org/mcp --header "Authorization: Bearer <token>"
```

This works with any assistant that lets you set a header. That includes custom connectors in Claude, on every plan,
where the member enters the `Authorization` header when they add the connector
([Claude's connector documentation](https://claude.com/docs/connectors/building/authentication), checked
1 January 2027). On Claude's Team and Enterprise plans everyone using the connector shares the one token, so
they would all act as the member it belongs to. We haven't checked other assistants.

An API token can do anything the API can on the member's account. Each member has only one, which has two effects:

- Creating a new token for an assistant stops the old one working, along with anything else that was using it.
- The member disconnects an assistant by deleting the token, which also disconnects everything else that uses it.

Admins can't use the endpoint at all: their token is refused. An admin can change much more than their own records,
which is too much to hand to an assistant. An admin who wants to use one needs a separate, ordinary account. If OAuth
replaces the API token, it has to refuse admins too.

### Later: OAuth (#591)

The API token is enough for a member to connect an assistant, so OAuth isn't needed to start. OAuth would let a member
connect an assistant from a "Connect" button, see what it asks to do, give only that (for example jobs only), and
disconnect it on their account page without affecting anything else. The MCP side is ready for it: the endpoint only
asks something to turn a token into a member (`GrowstuffMcp::ApiTokenVerifier`), so an OAuth token verifier can take its
place.

What Growstuff would need to add, all inside the app:

- An OAuth authorization server, most likely the Doorkeeper gem, with a consent page and a page listing connected apps.
- Client registration that assistants can do themselves: Dynamic Client Registration or a Client ID Metadata Document.
- PKCE (S256), refresh tokens that rotate, and scopes such as `jobs` and `seeds`.
- Two small discovery documents under `/.well-known/` saying where to sign in.

That is a bigger job than this first version, perhaps one to two weeks of part-time work with tests, and it would
also benefit the v1 API and the Android app.

## Questions still open

- Should Growstuff offer this at all?
- Should changes made through MCP be marked on the record, such as "added by an assistant"?
- Which scopes would members want, if we add OAuth?
