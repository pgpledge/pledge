---
title: Performance
description: How fast pledge books transfers compared to pgledger, and how it was tested for correctness.
---

pledge is benchmarked against [pgledger](https://github.com/pgr0ss/pgledger), a double-entry
ledger written in PL/pgSQL, with pgbench. Both run in the same PostgreSQL 18 container on the same
laptop, with the same accounts and the same workload. Higher is better.

## Transfers per second

One client, `synchronous_commit` off so the numbers show the work each ledger does, not the disk:

:::bench[Single transfer, 1 client]{highlight="pledge"}
pledge: 5361
pgledger: 3547
:::

:::bench[Batch of two transfers, 1 client]{highlight="pledge"}
pledge: 6841
pgledger: 4327
:::

:::bench[Retry of an existing transfer, 1 client]{highlight="pledge"}
pledge: 4606
pgledger: 3141
:::

Eight clients at once, same settings:

:::bench[Single transfer, 8 clients]{highlight="pledge"}
pledge: 19517
pgledger: 13579
:::

:::bench[Batch of two transfers, 8 clients]{highlight="pledge"}
pledge: 18005
pgledger: 10089
:::

## Bigger batches

With durable commits on, larger batches pay off most: `create_transfers` writes a whole batch in
one statement. Transfers per second at 8 clients, median of three runs:

:::bench[Batches of 10 transfers]{highlight="pledge"}
pledge: 7956
pgledger: 5362
:::

:::bench[Batches of 100 transfers]{highlight="pledge"}
pledge: 10633
pgledger: 4913
:::

## Storage

Each transfer and its two entries take about 16% less space:

:::bench[Bytes per transfer]{highlight="pledge"}
pledge: 627 B
pgledger: 748 B
:::

## Round by round

pledge was built in rounds, each one measured with the same benchmark. pgledger doesn't change
between rounds, so its line shows how much the test machine itself moved.

::::::tabs
:::::tab[Single transfer]
::::linechart[Time per call, 1 client]{labels="R1 R2 R3 R4 R5 R6 R7 R8 R9" unit="ms" better="lower"}
pledge: 0.24 0.197 0.195 0.183 0.201 0.2 0.184 0.169 0.187; pgledger: 0.264 0.275 0.272 0.314 0.301 0.291 0.351 0.251 0.282
::::

::::linechart[Transfers per second, 8 clients]{labels="R1 R2 R3 R4 R5 R6 R7 R8 R9" better="higher"}
pledge: 15087 16141.4 17887.8 19825.9 16317.9 15997 19309.3 17968.8 19517.4; pgledger: 11179.2 11489.1 11093.1 12186.1 11634.5 11161.6 11704 13851.3 13578.7
::::
:::::
:::::tab[Batch of two]
::::linechart[Time per call, 1 client]{labels="R1 R2 R3 R4 R5 R6 R7 R8 R9" unit="ms" better="lower"}
pledge: 0.386 0.316 0.262 0.275 0.298 0.313 0.292 0.286 0.292; pgledger: 0.569 0.493 0.435 0.453 0.496 0.468 0.467 0.411 0.462
::::

::::linechart[Transfers per second, 8 clients]{labels="R1 R2 R3 R4 R5 R6 R7 R8 R9" better="higher"}
pledge: 14380.8 14357.6 16022.2 17675.4 17556.4 16044.6 17374.2 17842 18005.2; pgledger: 8418.6 8763.2 9500.8 9552.8 10771.2 8851.4 8852.2 8883.2 10088.8
::::
:::::
:::::tab[Retry]
::::linechart[Time per call, 1 client]{labels="R1 R2 R3 R4 R5 R6 R7 R8 R9" unit="ms" better="lower"}
pledge: 0.325 0.274 0.232 0.213 0.254 0.578 0.248 0.235 0.217; pgledger: 0.38 0.356 0.304 0.287 0.383 0.404 0.346 0.32 0.318
::::

::::linechart[Transfers per second, 8 clients]{labels="R1 R2 R3 R4 R5 R6 R7 R8 R9" better="higher"}
pledge: 8824.5 13186.3 17493.1 17567.2 16766.8 4397.9 14886.9 18522.3 16046.3; pgledger: 11073.1 8530.3 11368.6 12399.9 10904.4 11292.5 11172 10019.4 11168.3
::::
:::::
::::::

What changed in each round:

| Round | Change |
|-------|--------|
| R1 | Benchmark harness fixed |
| R2 | One write statement per call |
| R3 | Fewer indexes, guard triggers |
| R4 | Client-supplied ids, smaller entries |
| R5 | Id operators in `pg_catalog`, error codes |
| R6 | Per-transfer metadata: a regression on retries, fixed in R7 |
| R7 | Plan fix, Rust review |
| R8 | Generic plans: the write path stops replanning every call |
| R9 | JSON error details (error path only) |

## Where the speed comes from

- **One statement per call.** Locking the accounts, checking balances and writing the transfer
  and both entries happen in one SQL statement, prepared once per connection.
- **No replanning.** The write function always uses its cached plan; before, PostgreSQL replanned
  every call, which cost about 30% of the server time.
- **16-byte ids.** Ids are stored as UUIDv7 values and shown as text like `pla_01K9...` only when
  you read them.

## Tested for correctness

Speed only counts if the books stay straight. Besides the unit tests, three validation suites run
against a real database (`just validate`):

| Suite | What it does | Result |
|-------|--------------|--------|
| Bank | Concurrent transfers while connections are killed at random | 18,726 transfers, 197 killed connections, 0 violations |
| Model | Random operations checked against a simple in-memory ledger | 8,000 operations, 0 mismatches |
| Berka | Replays the PKDD'99 Czech bank dataset | 1,056,304 transfers, 904,603 running balances match the dataset exactly |

After each suite `pledge.verify()` passes, every currency sums to zero and every balance matches
the expected value.

## Run it yourself

```sh
just docker-bench PROFILE=quick   # about a minute
just docker-bench PROFILE=cpu     # the numbers above
just validate                     # the three validation suites
```

Results are written to `bench/results/`. See
[bench/README.md](https://github.com/pgpledge/pledge/blob/main/bench/README.md) for every option.
