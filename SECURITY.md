# Security notes / pre-deployment gates

- [ ] Verify the BNB/USD Chainlink-compatible feed address for the exact chain.
- [ ] Test positive oracle answers, stale rounds, zero timestamps, decimal handling and rounding.
- [ ] Add and run unit tests for minting, case normalization, duplicates, transfers, payment resolution and reward cap.
- [ ] Review external-call ordering and refund behavior; consider pull refunds / reentrancy guard.
- [ ] Decide whether contract-held NAME supply needs a controlled allocation/release mechanism.
- [ ] Decide if a lost-key recovery or username expiry policy is intentionally out of scope.
- [ ] Independently audit the contract before mainnet.
- [ ] Mainnet deployment requires explicit owner approval and a separate deployment review.

This prototype is unaudited and is not production-ready.
