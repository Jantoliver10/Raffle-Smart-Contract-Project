## Foundry

**Foundry is a blazing fast, portable and modular toolkit for Ethereum application development written in Rust.**

Foundry consists of:

- **Forge**: Ethereum testing framework (like Truffle, Hardhat and DappTools).
- **Cast**: Swiss army knife for interacting with EVM smart contracts, sending transactions and getting chain data.
- **Anvil**: Local Ethereum node, akin to Ganache, Hardhat Network.
- **Chisel**: Fast, utilitarian, and verbose solidity REPL.

## Documentation

https://book.getfoundry.sh/

## Usage

### Build

```shell
$ forge build
```

### Test

```shell
$ forge test
```

### Forked tests using Alchemy (Sepolia)

Create a `.env` file (you can copy `.env.example`) and set `SEPOLIA_RPC_URL` to your Alchemy URL, then run:

```shell
./scripts/test-fork.sh
# or pass extra forge args:
./scripts/test-fork.sh --match-test MyTest
```

### Format

```shell
$ forge fmt
```

### Gas Snapshots

```shell
$ forge snapshot
```

### Anvil

```shell
$ anvil
```

### Deploy

```shell
$ forge script script/DeployRaffle.s.sol --rpc-url <your_rpc_url> --broadcast
```

If you want to use a specific signer, export a private key before running the script:

```shell
$ export PRIVATE_KEY=0xYOUR_PRIVATE_KEY
$ forge script script/DeployRaffle.s.sol --rpc-url <your_rpc_url> --broadcast
```

### Cast

```shell
$ cast <subcommand>
```

### Help

```shell
$ forge --help
$ anvil --help
$ cast --help
```
