# bidama-seikai

seikai (正解) — the correct answers: the golden set a factory is graded
against. A corpus of tasks with their human verdicts; scoring returns agreed
over total with every miss named; only-improve ratchet rows in heni's
baseline shape.

Part of the software-factory plan:
[software-factories.md](https://github.com/pleme-io/blackmatter-pleme/blob/main/docs/pleme-io-docs/software-factories.md).

## Flows — the factory's standing use cases

The `seikai/flows` level holds the factory's flows as typed data: a versioned
contract (`record flow`) plus a pure runner per flow. The first standing flow
is **`test_generation_v1`** — mutation-gated test generation, exactly as run
2026-12-08 (receipt: [bidama-fairu docs/FACTORY-RUN-1.md](https://github.com/pleme-io/bidama-fairu/blob/main/docs/FACTORY-RUN-1.md)):
ergo drafts a mutant-killing test, three mechanical gates dispose
(suite-green, mutant-killed, heni-ratio-rises), accepted tests land in the
package. The runner `seikai::flows::test_generation::generate_test` takes an
injected transport (live: `sodan::bedrock::converse`; tests: stubs, zero
spend). Its SLO baseline — the time series' first committed entry — is
`flows/test_generation/test_generation.baseline`.

## License

MIT — see [LICENSE](./LICENSE).
