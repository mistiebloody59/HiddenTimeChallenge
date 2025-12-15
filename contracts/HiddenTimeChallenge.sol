// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {FHE, ebool, euint8, euint64, externalEuint64} from "@fhevm/solidity/lib/FHE.sol";

import {ZamaEthereumConfig} from "@fhevm/solidity/config/ZamaConfig.sol";

/**
 * HiddenTimeChallenge
 *
 * - Owner sets encrypted thresholds (bronze/silver/gold) via external handles + proof.
 * - User submits encrypted time (externalEuint64 + proof).
 * - Contract computes encrypted rank:
 *     3 -> gold (best)
 *     2 -> silver
 *     1 -> bronze (fallback)
 * - Contract stores user's encrypted time + encrypted rank handle.
 * - Rank handle is made publicly decryptable (so frontend / relayer can publicDecrypt it).
 *
 * Notes:
 * - All FHE ops are symbolic; fromExternal verifies attestation and returns handles.
 * - No FHE operations in view/pure functions. Only handles returned there.
 */
contract HiddenTimeChallenge is ZamaEthereumConfig {
    /* -------- Ownable -------- */
    address public owner;
    modifier onlyOwner() {
        require(msg.sender == owner, "Not owner");
        _;
    }

    constructor() {
        owner = msg.sender;
    }

    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "zero owner");
        owner = newOwner;
    }

    /* -------- Reentrancy guard -------- */
    uint256 private _locked = 1;
    modifier nonReentrant() {
        require(_locked == 1, "reentrancy");
        _locked = 2;
        _;
        _locked = 1;
    }

    /* -------- Encrypted thresholds (hidden policy) --------
     - eGoldThreshold: time <= this => gold
     - eSilverThreshold: time <= this => silver (if not gold)
     - eBronzeThreshold: time <= this => bronze (if not silver/gold)
     thresholds are kept encrypted (not made public by default)
  */
    euint64 private eGoldThreshold;
    euint64 private eSilverThreshold;
    euint64 private eBronzeThreshold;

    event ThresholdsUpdated();
    event Submitted(address indexed user, bytes32 rankHandle);

    /**
     * Owner sets encrypted thresholds using external handles (from relayer).
     * The proof (attestation) is used by FHE.fromExternal.
     */
    function setThresholds(
        externalEuint64 _bronze,
        externalEuint64 _silver,
        externalEuint64 _gold,
        bytes calldata proof
    ) external onlyOwner {
        // Convert external handles -> euint64 handles (verifies attestation)
        eBronzeThreshold = FHE.fromExternal(_bronze, proof);
        eSilverThreshold = FHE.fromExternal(_silver, proof);
        eGoldThreshold = FHE.fromExternal(_gold, proof);

        // Allow contract to use these handles in future transactions
        FHE.allowThis(eBronzeThreshold);
        FHE.allowThis(eSilverThreshold);
        FHE.allowThis(eGoldThreshold);

        emit ThresholdsUpdated();
    }

    /* -------- Applications -------- */
    struct Application {
        euint64 eTime; // user's encrypted time
        euint8 eRank; // encrypted rank: 1/2/3
        bool decided;
    }

    mapping(address => Application) private apps;

    /**
     * User submits encrypted time (external handle + proof).
     * Contract computes encrypted rank and makes rank handle public-decryptable.
     *
     * Note: function named `submit` to keep parity with your examples.
     */
    function submit(externalEuint64 encTime, bytes calldata proof) external nonReentrant {
        // Convert external -> internal handle
        euint64 eT = FHE.fromExternal(encTime, proof);

        // Allow contract and user access to their submitted handle
        FHE.allowThis(eT);
        FHE.allow(eT, msg.sender);

        // Compute encrypted comparisons
        // Lower time is better: gold if eT <= eGoldThreshold, etc.
        ebool isGold = FHE.le(eT, eGoldThreshold);
        ebool isSilver = FHE.le(eT, eSilverThreshold);
        // bronze is fallback (no need to check), but we'll use nested select

        // Create encrypted constants for ranks
        euint8 rankGold = FHE.asEuint8(3);
        euint8 rankSilver = FHE.asEuint8(2);
        euint8 rankBronze = FHE.asEuint8(1);

        // Nested select: if gold -> 3, else if silver -> 2, else -> 1
        // select(cond, ifTrue, ifFalse)
        euint8 maybeSilverOrBronze = FHE.select(isSilver, rankSilver, rankBronze);
        euint8 finalRank = FHE.select(isGold, rankGold, maybeSilverOrBronze);

        // Store application and allow contract access
        Application storage A = apps[msg.sender];
        A.eTime = eT;
        FHE.allowThis(A.eTime);
        A.eRank = finalRank;
        FHE.allowThis(A.eRank);
        A.decided = true;

        // Make the rank publicly decryptable (so frontend can publicDecrypt)
        FHE.makePubliclyDecryptable(A.eRank);

        emit Submitted(msg.sender, FHE.toBytes32(A.eRank));
    }

    /* -------- Getters (only return handles; no FHE ops in view) -------- */

    // Public handle for user's rank (bytes32). If not decided - returns zero.
    function getDecisionHandle(address who) external view returns (bytes32) {
        Application storage A = apps[who];
        if (!A.decided) return bytes32(0);
        return FHE.toBytes32(A.eRank);
    }

    // My submitted handles (time, rank) so frontend can call userDecrypt or publicDecrypt.
    function getMySubmittedHandles() external view returns (bytes32 timeHandle, bytes32 rankHandle) {
        Application storage A = apps[msg.sender];
        return (FHE.toBytes32(A.eTime), FHE.toBytes32(A.eRank));
    }
}
