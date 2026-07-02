# Gridlock — Competitive Block-Stacking Battle for Celo MiniPay

Gridlock is an ultra-fast, highly optimized competitive block-stacking battle game designed explicitly to run inside Celo MiniPay's in-app web browser on Android. Built as a single-file application with procedural sound synthesis and a custom Canvas2D rendering engine, Gridlock eliminates dependencies on heavy game engines or static audio assets, ensuring loading speeds of under 1 second.

This repository contains the complete full-stack web3 implementation:
1. **Frontend (`/index.html` & `/public/index.html`):** Single-page application with responsive Canvas2D grid rendering, tactile mobile-first swipe controls, custom vector piece styles, full Web Audio API procedural sound synthesizer, and Celo Mainnet Viem wallet interactions.
2. **Smart Contract (`/GridlockGame.sol`):** Solidity smart contract handling hourly Blitz leaderboard pools (with custom dev rakes), 1v1 multi-token match escrow systems, and daily ranked Bot Battle entries.
3. **Next.js App wrapper (`/app/page.tsx`):** A lightweight client router directing standard root traffic instantly to the optimized game engine.

---

## Technical Stack & Mechanics

### 1. Game Engine & Visual Identity
- **Rendering:** Custom Canvas2D grid (10 columns x 20 rows). Cells scale dynamically using browser `ResizeObserver` events to fit any device viewport.
- **Piece Design:** Seven standard Tetromino blocks (I, O, T, S, Z, J, L) styled with an industrial slate look. Instead of flat color fills, each block type features a unique tactile geometric texture (e.g., horizontal stripes, crosshatches, dot rings) drawn dynamically via pattern buffers.
- **Controls:** Optimized touch gestures:
  - **Swipe Left/Right:** Slide piece
  - **Swipe Up:** Swap with Held piece
  - **Swipe Down:** Instant Hard Drop
  - **Tap:** Clockwise Rotation
- **Keyboard Fallback:** Arrow Keys (Move/Soft Drop/Rotate), Spacebar (Hard Drop), `KeyH` (Hold piece).

### 2. Procedural Audio Engine (Web Audio API)
Every soundtrack and sound effect is synthesized procedurally in real-time, requiring zero asset downloads:
- **Background Music:** An adaptive 120 BPM deep industrial synthesizer looping dynamic sine bass pads, square-wave arpeggios, and highpass-filtered noise hi-hats. Frequency intensity rises as level or high score increases.
- **Sfx:** Custom low-sine thuds (Placing blocks), ascending multi-note chime chords (Line clears), square clicking (Rotation), bandpass downward noise whooshes (Hard drops), and low-sine rumbling (Receiving garbage).

### 3. Game Modes
1. **Bot Battle:** Practice for free or enter ranked daily battles. An adaptive AI opponent evaluates best placements in real-time using a weighted Column-Height heuristic:
   $$Score = (TotalHeight \times -0.52) + (ClearedLines \times 0.76) + (Holes \times -0.38) + (Bumpiness \times -0.19)$$
2. **Blitz Mode:** A high-speed, 60-second timed lines race. Scores are submitted on-chain and ranked hourly.
3. **1v1 Duel:** Real-time dual boards. Clear 2+ lines to inject gray garbage blocks into the opponent's bottom grid. First to overflow loses.

---

## Smart Contract Deploy & Setup

The `GridlockGame.sol` contract acts as a non-custodial escrow manager for stablecoin gaming.

### Supported Stablecoins (Celo Mainnet)
- **USDm:** `0x4F604735c1cF31399C6E711D5962b2B3E0225AD3`
- **USDT:** `0x48065fbBE25f71C9282ddf5e1cD6D6A887483D5e`
- **USDC:** `0xcebA9300f2b948710d2653dD7B07f33A8B32118C`

### Steps to Deploy
1. Compile the Solidity code in `GridlockGame.sol` using Solidity Compiler `v0.8.20` (or higher).
2. Deploy the contract to **Celo Mainnet** (Chain ID: `42220`):
   - Provide your designated developer payout wallet address (`_devWallet`) in the constructor.
   - Deploy transaction can be signed via standard tools like Hardhat, Foundry, or Remix IDE.
3. Record your deployed contract address.
4. Open `/public/index.html` (and `/index.html`) and replace the default proxy address in the `appState` configuration with your live address:
   ```javascript
   const appState = {
     contractAddress: 'YOUR_DEPLOYED_CONTRACT_ADDRESS',
     ...
   };
   ```

---

## Local Development & Run Guide

### Quick Start
To run the Next.js development server locally inside AI Studio:
1. Ensure dependencies are in place:
   ```bash
   npm install
   ```
2. Run the server:
   ```bash
   npm run dev
   ```
3. Open your browser to `http://localhost:3000` or view it in the interactive AI Studio frame. The Next.js router will seamlessly serve the frontend game lobby.

### Standard Build
For production builds (producing highly optimized output in `dist/` or `.next/`):
```bash
npm run build
npm start
```

---

## License
This project is licensed under the **MIT License**. Feel free to audit, fork, and build upon it!
