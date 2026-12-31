# Reading seed packets on Hugging Face

Date: 2026-12-29

Status: proposed. Nothing here has been built, and no account has been made.

## Aim

Read the packet photos waiting on Growstuff in batches on Hugging Face, using an open model, and turn what is read into suggestions for each seed's owner.

Today `script/ocr/suggest_seed_facts.py` does this on one person's computer with their own Copilot or Claude sign-in. That works, but only while that person is at their computer. A Growstuff account means others can run it, and the cost belongs to Growstuff.

## How it would work

1. Someone starts a batch with one command, then can close their laptop.
2. A small Hugging Face [Job](https://huggingface.co/docs/hub/jobs-overview) runs our script. It asks the Growstuff API which packets are waiting and downloads their photos.
3. For each packet, the script sends the front and back to the model through [Inference Providers](https://huggingface.co/docs/inference-providers) and gets the facts back in the same request.
4. The results become suggestions on the seeds, and CropBot tells the owners. Owners still choose what to save.

The Job only coordinates, so it needs the cheapest machine, not a graphics card.

We found no batch service in the Inference Providers docs, where you hand over a pile of work and collect it later. The Job is what makes it a batch.

## Do we fetch the results, or are they pushed to us?

Either, because it is our script running there.

| | Fetch | Push |
|---|---|---|
| How | The Job writes a results file to private storage on Hugging Face. We download it and upload it to Growstuff | The Job sends each packet's suggestions to the Growstuff API as it goes |
| Growstuff admin token | Stays on our computer | Has to be stored on Hugging Face |
| Checking first | We can read the results before any owner is notified | Owners are notified straight away |
| Work for us | Two commands per batch | One, or none on a schedule |

**Start with fetch.** Move to push once we trust the results and have a token that can do less (step 5).

## Model

Try `Qwen/Qwen4-35B-A3B` first. It takes images, has an Apache 2.0 licence, and many of its hosts can return answers in a fixed format. We have not tried it on a packet yet, so step 3 compares it with Claude Haiku before we commit to it.

## Cost

About **US$2 per 1,000 packets**. This is an estimate to check in step 3, not a quote. It assumes:

- two photos per packet, 3,000 pixels on the long side, at about 1 token per 32 x 32 pixels
- about 15,000 tokens in and 2,000 out per packet
- US$0.06 per million tokens in and US$0.36 out, the top of the range listed on 29 December 2026 (the lowest was US$0.02 and US$0.15)

The Job's machine is US$0.01 an hour. Storage for the results file should be tiny, but we have not checked its price.

## Steps

### 1. Make the account

- Make an ordinary **user** account called `growstuff`, not an organisation. Billing model use to an organisation needs a paid Team or Enterprise plan. The name looked free on 29 December 2026.
- Use a shared Growstuff email address, turn on two-factor sign-in, and make sure at least two people can get in.
- Buy a small amount of credit. Free accounts [no longer get any](https://huggingface.co/docs/inference-providers/pricing). Leave automatic top-ups off, if they are offered, so the credit is also the spending limit.
- Make a fine-grained token that can only call models. The Job gets this one, not the token used to start Jobs.

### 2. Change the script

- In `script/ocr/packet_readers`, add a Hugging Face reader beside Copilot and Claude
- In `suggest_seed_facts.py`, add an option to write the results to a file, saved after each packet so a stopped Job loses little
- Add another to upload suggestions from a results file, without reading the photos again

The prompt and the list of facts stay the same, so the two models can be compared fairly. The fixed answer format needs testing with the chosen host, as they differ in what they accept.

### 3. Compare the models

Run both models from a laptop on the same 20 packets, without uploading. Include hard ones: tilted, pale text on colour, and handwriting. Check every fact against the photos and count:

- wrong facts, which matter most because an owner may accept them
- missed facts
- packets that failed
- the real cost and time per packet

**Go ahead only if Qwen gives no more wrong facts than Haiku.** If it does worse, try `Qwen/Qwen3.8-27B`, or stay with Haiku. Also try Qwen with its reasoning turned down, which costs less.

### 4. Run a batch and fetch it

Start with 20 packets, then 100. The command would look something like this (the last three options are the new ones from step 2):

```sh
hf jobs run --detach --timeout 2h --secrets HF_TOKEN \
  -v ./script/ocr:/ocr -v hf://buckets/growstuff/packet-facts:/results \
  python:3.13 python /ocr/suggest_seed_facts.py \
  --limit 100 --reader huggingface --output /results/batch-1.jsonl
```

- `HF_TOKEN` must be set to the token that can only call models. Otherwise the command passes on the sign-in of whoever runs it.
- Set the timeout. Jobs stop after 30 minutes by default.
- Upload each batch before starting the next. A packet stays in the queue until its suggestions are uploaded, so it would be read twice.

### 5. Push, and perhaps schedule

Only if fetching becomes a chore:

- Let CropBot write suggestions and nothing else. At the moment that takes an admin's token, which could change anything on the site if it leaked.
- Store CropBot's token as a Job secret and run the script with `--upload`.
- Hugging Face can run the Job daily or weekly. Keep `--limit` on it, to cap the cost.

## Risks

- **Photos leave Growstuff.** They are already public, but may show handwriting or something in the background. Hugging Face says it [does not store what is sent](https://huggingface.co/docs/inference-providers/security), but each host has its own policy. Pick one host, read its policy, and name it in the request so photos don't go to others.
- **Wrong facts.** The model will make some mistakes. Nothing is saved to a seed until its owner accepts it.
- **Too many notifications.** Someone with 50 packets would get 50. Look at how many each owner would get before the first large upload.
- **Prices and models change.** Check both before a large batch.

## To decide

1. Who pays for the credit, and how much to start with?
2. Which email address owns the account, and who else has access?
3. Does our privacy policy cover sending members' photos to an outside AI service, or does it need a line added?

## Stopping

Suspend any scheduled Job, delete the tokens and let the credit run out. The script would still work with Claude, and suggestions already on seeds stay.

---

Drafted with Claude Code (claude-opus-5-6).
