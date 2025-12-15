---
# 🟣 **ZAMA • Hidden Time Challenge — Fully Homomorphic Encrypted Ranking System**

A privacy-preserving on-chain ranking challenge built entirely on **Zama’s FHEVM**. Users submit their **encrypted time
results**, the contract evaluates the rank **inside homomorphic computation**, and **only the encrypted rank handle**
becomes decryptable.

No user time is ever revealed.
---

# ✨ Overview

Hidden Time Challenge is a minimal but powerful demonstration of **fully homomorphic encrypted scoring**:

- Users submit **encrypted time** (in seconds)
- Owner configures **encrypted thresholds** for:
  - 🥉 Bronze
  - 🥈 Silver
  - 🥇 Gold

- Contract privately computes the user’s encrypted rank:
  - `3 → gold`
  - `2 → silver`
  - `1 → bronze`

- Only the **rank handle** becomes publicly decryptable
- The actual times & thresholds remain **fully encrypted forever**

The frontend uses **Zama Relayer SDK** to:

- Encrypt the user time
- Submit ciphertexts + attestation proof
- Publicly decrypt or privately decrypt the resulting rank
- Allow owner to set encrypted thresholds

---

# 🔒 Key Features

### 1️⃣ Fully Encrypted User Time Input

User’s time is encrypted client-side via Relayer SDK:

```ts
const enc = relayer.createEncryptedInput(contractAddress, user);
enc.add64(seconds);
const { handles, inputProof } = await enc.encrypt();
```

Only ciphertext handles go to the blockchain.

---

### 2️⃣ Encrypted Threshold Policy (Owner Only)

Owner uploads **three encrypted thresholds**:

| Rank   | Condition (encrypted)     |
| ------ | ------------------------- |
| Gold   | `time <= goldThreshold`   |
| Silver | `time <= silverThreshold` |
| Bronze | fallback                  |

The thresholds are stored on-chain as:

```solidity
euint64 private eGoldThreshold;
euint64 private eSilverThreshold;
euint64 private eBronzeThreshold;
```

The values are **never** revealed.

---

### 3️⃣ Private On-Chain Ranking via FHEVM

Homomorphic evaluation:

```solidity
ebool isGold   = FHE.le(eT, eGoldThreshold);
ebool isSilver = FHE.le(eT, eSilverThreshold);

euint8 rankGold   = FHE.asEuint8(3);
euint8 rankSilver = FHE.asEuint8(2);
euint8 rankBronze = FHE.asEuint8(1);

euint8 maybeSilverOrBronze = FHE.select(isSilver, rankSilver, rankBronze);
euint8 finalRank           = FHE.select(isGold, rankGold,  maybeSilverOrBronze);
```

Computation happens **inside the encrypted domain**. No plaintexts ever touch the EVM.

---

### 4️⃣ Publicly Decryptable Rank

The contract exposes:

```solidity
FHE.makePubliclyDecryptable(A.eRank);
```

This enables:

- `publicDecrypt()` — anyone can read rank (3/2/1)
- `userDecrypt()` — user-only private decryption with EIP-712 authorization

The user can also decrypt their own encrypted `time` and `rank`.

---

### 5️⃣ Neon-Themed Frontend + ZAMA Logger

The frontend includes:

- Wallet connect (Ethers v6)
- Relayer SDK integration (`initSDK`, `createInstance`, `encrypt`)
- Encrypted submit flow
- Public decrypt
- User decrypt with ephemeral keypair + EIP-712
- Admin panel to set encrypted thresholds
- **Fully instrumented ZAMA-style neon console logger** with EVENT, STEP, TX, SUCCESS, ERROR, BLOCK

---

# 📦 Project Structure

```
contracts/
  └── HiddenTimeChallenge.sol

frontend/
  └── index.html
      ├── ZAMA Logger
      ├── Relayer SDK integration
      └── Encrypted flows UI

project/
  ├── server.js
  ├── hardhat.config.ts
  ├── package.json
  ├── scripts/
  │    └── deploy.ts
  └── README.md (this file)
```

---

# 🔧 Smart Contract Overview

### `setThresholds(_bronze, _silver, _gold, proof)` — owner only

Stores encrypted thresholds:

- Attestation proof validated via `FHE.fromExternal`
- All thresholds become encrypted `euint64`
- Contract receives permission to use them with `FHE.allowThis(...)`

Emits:

```
event ThresholdsUpdated();
```

---

### `submit(encTime, proof)` — anyone

User submits encrypted time.

Contract executes:

1. Imports ciphertext → `euint64`
2. Grants access: `FHE.allow(eT, user)` `FHE.allowThis(eT)`
3. Compares encrypted time to encrypted thresholds
4. Computes rank using nested FHE selects
5. Stores encrypted application
6. Makes rank publicly decryptable

Emits:

```
event Submitted(user, encryptedRankHandle);
```

---

### `getDecisionHandle(user)`

Returns the **public-decryptable rank handle** (`bytes32`). Value is **still encrypted** until frontend decrypts it.

---

### `getMySubmittedHandles()`

Allows the user to decrypt their own encrypted values privately.

Returns `(timeHandle, rankHandle)`.

---

# 🔐 FHE Logic Summary

```
if (time <= goldThreshold)   → rank = 3
else if (time <= silverThr)  → rank = 2
else                          → rank = 1
```

All comparisons are homomorphic (`FHE.le`, `FHE.select`).

Thresholds and times are fully encrypted end-to-end.

---

# 🌐 Frontend Flow

### ✔ 1. Connect wallet

Using `BrowserProvider` from Ethers v6.

### ✔ 2. Initialize Relayer SDK

Using:

```
await initSDK();
createInstance({ ...SepoliaConfig, network: window.ethereum });
```

### ✔ 3. Encrypt time & submit

With ZAMA Logger instrumenting:

- EVENT: "Submit encrypted time"
- STEP: "Encrypting input..."
- TX: "Calling submit(...)"
- SUCCESS: "submit() confirmed"

### ✔ 4. Public decrypt

`relayer.publicDecrypt([rankHandle])` Anyone can read numeric rank.

### ✔ 5. User decrypt

Using:

- ephemeral keypair
- EIP-712 signature
- relayer.userDecrypt(...)

### ✔ 6. Owner uploads encrypted thresholds

Same encryption flow, but with 3 inputs instead of 1.

---

# 🔄 Data Flow Diagram

```
User Browser
  │
  │ (encrypt time)
  ▼
Relayer SDK
  │  → handles + attestation proof
  ▼
Smart Contract (FHEVM)
  │ encrypted comparisons
  ▼
Encrypted Rank (euint8)
  │
  ├── publicDecrypt(handle)
  └── userDecrypt(handle, EIP-712)
```

---

# 🛡 Security Properties

- ✔ No plaintext ever touches the contract
- ✔ All thresholds remain secret
- ✔ All comparisons are FHE-secure
- ✔ Reentrancy protected
- ✔ Owner-only admin actions enforced
- ✔ Public decrypt enabled only for **rank** (not time)
- ✔ Users can decrypt their own values via authenticated flow

---

# 🚀 Deployment

### Install dependencies

```
npm install
```

### Compile

```
npx hardhat compile
```

### Deploy to Sepolia

```
npx hardhat run scripts/deploy.ts --network sepolia
```

Update frontend:

```js
const CONTRACT_ADDR = "0xFEA7784aCA7E2B1285E0db9a364450B00e1BdC8c";
```

---

# ▶️ Run Frontend

Inside of the project root, run:

```bash
npm run start
```

## Open http://localhost:3001 in your browser.

---

# 📚 Tech Stack

- **Zama FHEVM**
- **Zama Relayer SDK**
- **Solidity 0.8.24**
- **Ethers.js v6**
- **Sepolia Testnet**
- **Neon ZAMA Logger**

---

# 📄 License

MIT

---

# 🤝 Credits

Built with ❤️ using **Zama’s Fully Homomorphic Encryption stack**.

---
