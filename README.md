# NAME Protocol

A BNB Smart Chain username payment identity prototype.

## Current design
- Register a unique username for a live-oracle-priced 0.50 USD equivalent in BNB.
- Username characters: ASCII letters, digits and underscore; 3–24 characters; case-insensitive.
- One active username per wallet in v1.
- A username can be transferred; payments resolve to its current owner.
- Send NAME balances using a username or wallet address.
- A first-time eligible minter receives 1,000 NAME from a capped 35,000,000 NAME reward pool.
- Initial supply: 100,000,000 NAME, held by the contract as its token/reward treasury.

## Important compatibility note
This is deliberately a single integrated contract. It does **not** implement the full BEP-20/ERC-20 or ERC-721 standard interfaces. Those standards contain colliding function selectors (notably `approve(address,uint256)` and `transferFrom(address,address,uint256)`). The contract uses explicit custom functions instead.

## Development status
Prototype only. Not audited. Do not deploy to mainnet or accept real funds until the correct BSC oracle address is independently verified, tests are complete, and a professional security review is done.

## Build
Requires Node.js 20+.

```bash
npm install
npm run compile
npm test
```

Set `BSC_TESTNET_RPC_URL`, `DEPLOYER_PRIVATE_KEY`, and `BSC_TESTNET_PRICE_FEED` in a local `.env` file. Never commit `.env` or share a private key/seed phrase in chat.
