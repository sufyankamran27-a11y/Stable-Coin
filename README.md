# Stable-Coin

A Foundry project for a collateral-backed USD stablecoin. CSC is minted against deposited ETH and each position must remain at least 150% collateralized.

## How it works

Users deposit ETH into `StableCoinEngine`. The engine tracks collateral and CSC debt per user. It values collateral with a Chainlink ETH/USD `AggregatorV3Interface` feed and permits minting only when ETH collateral is worth at least 150% of debt. Users repay by returning CSC to the engine, which burns the tokens and reduces debt. Withdrawals are checked against the same ratio before ETH is sent.

Each successful mint has a flat $1 fee, paid separately in ETH to the configured treasury. The ETH amount comes from the feed answer and its decimals. Excess payment is refunded; a failed mint reverts the fee transfer and state changes. Invalid/nonpositive feed answers revert.

## Architecture

- `src/CustomStableCoin.sol`: OpenZeppelin ERC20 (18 decimals), named Custom Stable Coin (CSC); only the configured engine can mint or burn.
- `src/StableCoinEngine.sol`: collateral, debt, valuation, fee, repayment and withdrawal logic with reentrancy protection and owner controlled treasury updates.
- `script/Deploy.s.sol`: deploys the token and engine, then authorizes the engine.
- `test/StableCoin.t.sol`: unit tests with a mock ETH/USD feed.

## Installation and testing

Foundry is required. OpenZeppelin Contracts and forge-std are included in `lib/`.

```sh
forge build
forge test -vv
```

## Deployment

Copy `.env.example` to `.env` and set `SEPOLIA_RPC_URL`, `PRIVATE_KEY`, `TREASURY_ADDRESS`, and `CHAINLINK_ETH_USD_FEED` for the chosen network. `.env` is ignored by git; keys are read from the environment and are never in source.

Anvil (start `anvil` separately; use a local funded Anvil key):

```sh
forge script script/Deploy.s.sol:Deploy --rpc-url http://127.0.0.1:8545 --broadcast
```

Sepolia:

```sh
forge script script/Deploy.s.sol:Deploy --rpc-url "$SEPOLIA_RPC_URL" --broadcast
```

For PowerShell, define those environment variables in the shell before invoking `forge script`. Set the feed address for the selected chain and confirm it returns ETH/USD with correct decimals before deployment.
