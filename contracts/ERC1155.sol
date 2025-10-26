// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "@openzeppelin/contracts/token/ERC1155/ERC1155.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "@openzeppelin/contracts/token/ERC1155/extensions/ERC1155Supply.sol";
import "@openzeppelin/contracts/utils/Strings.sol";

/**
 * @title BasedBadge
 * @dev ERC1155 multi-token for badges, certificates, and achievements
 * Token types:
 * - Non-transferable certificates
 * - Fungible event badges
 * - Limited achievement medals
 * - Workshop session tokens
 */
contract BasedBadge is ERC1155, AccessControl, Pausable, ERC1155Supply {
    using Strings for uint256;
    // --- Role definitions ---
    bytes32 public constant URI_SETTER_ROLE = keccak256("URI_SETTER_ROLE");
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");

    // --- Token ID ranges for organization ---
    uint256 public constant CERTIFICATE_BASE = 1000;
    uint256 public constant EVENT_BADGE_BASE = 2000;
    uint256 public constant ACHIEVEMENT_BASE = 3000;
    uint256 public constant WORKSHOP_BASE = 4000;

    // --- Token metadata structure ---
    struct TokenInfo {
        string name;
        string category;
        uint256 maxSupply;
        bool isTransferable;
        uint256 validUntil; // 0 = no expiry
        address issuer;
    }

    // --- Mappings ---
    // TODO: Add mappings
    mapping(uint256 => TokenInfo) public tokenInfo;
    mapping(uint256 => string) private _tokenURIs;
    mapping(address => uint256[]) public holderTokens;
    mapping(uint256 => mapping(address => uint256)) public earnedAt;

    // --- Counters for unique IDs ---
    uint256 private _certificateCounter;
    uint256 private _eventCounter;
    uint256 private _achievementCounter;
    uint256 private _workshopCounter;

    // --- Events ---
    event TokenTypeCreated(
        uint256 indexed tokenId,
        string name,
        string category
    );
    event BadgeIssued(uint256 indexed tokenId, address to);
    event BatchBadgesIssued(uint256 indexed tokenId, uint256 count);
    event AchievementGranted(
        uint256 indexed tokenId,
        address student,
        string achievement
    );

    constructor() ERC1155("") {
        // --- Setup roles ---
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(URI_SETTER_ROLE, msg.sender);
        _grantRole(PAUSER_ROLE, msg.sender);
        _grantRole(MINTER_ROLE, msg.sender);
    }

    function _addHolderToken(address holder, uint256 tokenId) internal {
        uint256[] storage list = holderTokens[holder];
        for (uint i = 0; i < list.length; i++) {
            if (list[i] == tokenId) return;
        }
        list.push(tokenId);
    }

    function _categoryBase(
        string memory category
    ) internal pure returns (uint256) {
        bytes32 k = keccak256(abi.encodePacked(category));
        if (k == keccak256(abi.encodePacked("certificate"))) {
            return CERTIFICATE_BASE;
        } else if (k == keccak256(abi.encodePacked("event"))) {
            return EVENT_BADGE_BASE;
        } else if (k == keccak256(abi.encodePacked("achievement"))) {
            return ACHIEVEMENT_BASE;
        } else if (k == keccak256(abi.encodePacked("workshop"))) {
            return WORKSHOP_BASE;
        } else {
            return 0;
        }
    }

    /**
     * @dev Create new badge or certificate type
     */
    function createBadgeType(
        string memory name,
        string memory category,
        uint256 maxSupply,
        bool transferable,
        string memory tokenURI
    ) public onlyRole(MINTER_ROLE) returns (uint256) {
        // TODO:
        // 1. Pick category range (CERTIFICATE_BASE, EVENT_BADGE_BASE, etc.)
        uint256 base = _categoryBase(category);
        require(base != 0, "Invalid catergory");
        // 2. Increment counter for uniqueness
        uint256 tokenId;
        if (base == CERTIFICATE_BASE) {
            tokenId = base + _certificateCounter++;
        } else if (base == EVENT_BADGE_BASE) {
            tokenId = base + _eventCounter++;
        } else if (base == ACHIEVEMENT_BASE) {
            tokenId = base + _achievementCounter++;
        } else {
            tokenId = base + _workshopCounter++;
        }
        // 3. Store TokenInfo
        tokenInfo[tokenId] = TokenInfo({
            name: name,
            category: category,
            maxSupply: maxSupply,
            isTransferable: transferable,
            validUntil: 0,
            issuer: msg.sender
        });
        // 4. Save URI
        // 5. Emit TokenTypeCreated
        // 6. Return tokenId
        _tokenURIs[tokenId] = tokenURI;
        emit TokenTypeCreated(tokenId, name, category);
        return tokenId;
    }

    /**
     * @dev Issue single badge/certificate to user
     */
    function issueBadge(
        address to,
        uint256 tokenId
    ) public onlyRole(MINTER_ROLE) {
        // TODO:
        // 1. Verify tokenId exists
        require(to != address(0), "Invalid recipient");
        require(
            tokenInfo[tokenId].issuer != address(0),
            "Token type not exist"
        );
        // 2. Check supply limit
        uint256 maxS = tokenInfo[tokenId].maxSupply;
        if (maxS > 0)
            require(totalSupply(tokenId) + 1 <= maxS, "Max supply reached");
        // 3. Mint token to user
        _mint(to, tokenId, 1, "");
        // 4. Record timestamp
        earnedAt[tokenId][to] = block.timestamp;
        // 5. Save to holderTokens
        _addHolderToken(to, tokenId);
        // 6. Emit BadgeIssued
        emit BadgeIssued(tokenId, to);
    }

    /**
     * @dev Batch mint badges for events
     */
    function batchIssueBadges(
        address[] memory recipients,
        uint256 tokenId,
        uint256 amount
    ) public onlyRole(MINTER_ROLE) {
        // TODO:
        require(
            tokenInfo[tokenId].issuer != address(0),
            "Token type not exist"
        );
        uint256 maxS = tokenInfo[tokenId].maxSupply;
        // Loop through recipients
        // Mint amount to each
        // Record timestamp
        if (maxS > 0) {
            uint256 totalToMint = recipients.length * amount;
            require(
                totalSupply(tokenId) + totalToMint <= maxS,
                "Max Supply reached"
            );
        }
        for (uint i = 0; i < recipients.length; i++) {
            address r = recipients[i];
            require(r != address(0), "Invalid recipient");
            _mint(r, tokenId, amount, "");
            earnedAt[tokenId][r] = block.timestamp;
            _addHolderToken(r, tokenId);
        }
        // Emit BatchBadgesIssued
        emit BatchBadgesIssued(tokenId, recipients.length);
    }

    /**
     * @dev Grant special achievement to student
     */
    function grantAchievement(
        address student,
        string memory achievementName,
        uint256 rarity
    ) public onlyRole(MINTER_ROLE) returns (uint256) {
        // TODO:
        require(student != address(0), "Invalid student");
        // 1. Generate achievement tokenId
        uint256 tokenId = ACHIEVEMENT_BASE + _achievementCounter++;
        // 2. Store TokenInfo (rarity affects maxSupply)
        tokenInfo[tokenId] = TokenInfo({
            name: achievementName,
            category: "achievement",
            maxSupply: rarity,
            isTransferable: false,
            validUntil: 0,
            issuer: msg.sender
        });
        // 3. Mint 1 achievement NFT
        _mint(student, tokenId, 1, "");
        earnedAt[tokenId][student] = block.timestamp;
        _addHolderToken(student, tokenId);
        // 4. Emit AchievementGranted
        emit AchievementGranted(tokenId, student, achievementName);
        // 5. Return tokenId
        return tokenId;
    }

    /**
     * @dev Create workshop series with multiple sessions
     */
    function createWorkshop(
        string memory seriesName,
        uint256 totalSessions
    ) public onlyRole(MINTER_ROLE) returns (uint256[] memory) {
        // TODO:
        require(totalSessions > 0, "Need sessions > 0");
        uint256[] memory ids = new uint256[](totalSessions);
        // 1. Loop for totalSessions
        for (uint i = 0; i < totalSessions; i++) {
            // 2. Generate tokenIds under WORKSHOP_BASE
            uint256 tokenId = WORKSHOP_BASE + _workshopCounter++;
            ids[i] = tokenId;

            // 3. Store TokenInfo
            tokenInfo[tokenId] = TokenInfo({
                name: string(
                    abi.encodePacked(
                        seriesName,
                        " - Session ",
                        (i + 1).toString()
                    )
                ),
                category: "workshop",
                maxSupply: 0,
                isTransferable: false,
                validUntil: 0,
                issuer: msg.sender
            });

            _tokenURIs[tokenId] = "";
            emit TokenTypeCreated(tokenId, tokenInfo[tokenId].name, "workshop");
        }
        // 4. Return array of session IDs
        return ids;
    }

    /**
     * @dev Set metadata URI
     */
    function setURI(
        uint256 tokenId,
        string memory newuri
    ) public onlyRole(URI_SETTER_ROLE) {
        // TODO: Store URI in mapping
        require(
            tokenInfo[tokenId].issuer != address(0),
            "Token type not exist"
        );
        _tokenURIs[tokenId] = newuri;
    }

    /**
     * @dev Get all tokens owned by a student
     */
    function getTokensByHolder(
        address holder
    ) public view returns (uint256[] memory) {
        // TODO: Return tokenId list
        return holderTokens[holder];
    }

    /**
     * @dev Verify badge validity
     */
    function verifyBadge(
        address holder,
        uint256 tokenId
    ) public view returns (bool valid, uint256 earnedTimestamp) {
        // TODO:
        // 1. Check balance > 0
        uint256 bal = balanceOf(holder, tokenId);
        if (bal == 0) return (false, 0);
        TokenInfo memory info = tokenInfo[tokenId];
        if (info.issuer == address(0)) return (false, 0);
        // 2. Check expiry (if any)
        if (info.validUntil != 0 && block.timestamp > info.validUntil)
            return (false, earnedAt[tokenId][holder]);
        // 3. Return status + timestamp
        return (true, earnedAt[tokenId][holder]);
    }

    /**
     * @dev Pause / unpause transfers
     */
    function pause() public onlyRole(PAUSER_ROLE) {
        _pause();
    }

    function unpause() public onlyRole(PAUSER_ROLE) {
        _unpause();
    }

    /**
     * @dev Restrict transferability and check pause
     */
    function _update(
        address from,
        address to,
        uint256[] memory ids,
        uint256[] memory values
    ) internal override(ERC1155, ERC1155Supply) whenNotPaused {
        // TODO: Restrict non-transferable tokens
        if (from != address(0) && to != address(0)) {
            for (uint i = 0; i < ids.length; i++) {
                require(
                    tokenInfo[ids[i]].isTransferable,
                    "This token is non-transferable"
                );
            }
        }
        super._update(from, to, ids, values);
    }

    /**
     * @dev Return custom URI
     */
    function uri(uint256 tokenId) public view override returns (string memory) {
        // TODO: return _tokenURIs[tokenId];
        string memory u = _tokenURIs[tokenId];
        if (bytes(u).length == 0)
            return
                string(
                    abi.encodePacked(super.uri(tokenId), tokenId.toString())
                );
        return u;
    }

    /**
     * @dev Check interface support
     */
    function supportsInterface(
        bytes4 interfaceId
    ) public view override(ERC1155, AccessControl) returns (bool) {
        return super.supportsInterface(interfaceId);
    }
}
