# Architecture

NAME combines a fungible balance ledger and transferable username registry in one Solidity contract.

`mintUsername("NAMEisMAMUN")` charges 0.50 USD worth of BNB using the configured price feed. Username keys are lowercased before hashing, so capitalization variants collide. A username transfer updates the owner mapping atomically. `sendNameToUsername` always resolves the current owner, not the original minter.

The contract intentionally uses custom `transferName` and `transferUsername` methods. It does not advertise full ERC-20/BEP-20 or ERC-721 compatibility because of standard selector collisions in a single contract.
