// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @notice Minimal Chainlink-compatible price feed interface.
interface IPriceFeed {
    function decimals() external view returns (uint8);
    function latestRoundData()
        external
        view
        returns (
            uint80 roundId,
            int256 answer,
            uint256 startedAt,
            uint256 updatedAt,
            uint80 answeredInRound
        );
}

/// @title NAME Protocol
/// @notice Single-contract prototype combining NAME balances and transferable usernames.
/// @dev Intentionally does NOT claim ERC-20/BEP-20 or ERC-721 compatibility. The standard
///      transferFrom/approve selectors conflict between those standards in a single contract.
contract NameProtocol {
    uint256 public constant INITIAL_SUPPLY = 100_000_000 ether;
    uint256 public constant AIRDROP_PER_MINT = 1_000 ether;
    uint256 public constant AIRDROP_CAP = 35_000_000 ether;
    uint256 public constant MINT_PRICE_USD_CENTS = 50;
    uint256 public constant MAX_USERNAME_LENGTH = 24;
    uint256 public constant MIN_USERNAME_LENGTH = 3;
    uint256 public constant MAX_PRICE_AGE = 1 hours;

    string public constant name = "NAME";
    string public constant symbol = "NAME";
    uint8 public constant decimals = 18;

    address public owner;
    IPriceFeed public priceFeed;
    bool public paused;
    uint256 public totalSupply;
    uint256 public airdropIssued;

    mapping(address => uint256) public balanceOf;
    mapping(bytes32 => address) private _usernameOwner;
    mapping(bytes32 => string) private _usernameText;
    mapping(address => bytes32) public usernameOf;
    mapping(address => bool) public hasClaimedAirdrop;
    mapping(bytes32 => bool) public isReserved;

    event Transfer(address indexed from, address indexed to, uint256 amount);
    event UsernameMinted(address indexed owner, bytes32 indexed usernameHash, string username, uint256 feeWei);
    event UsernameTransferred(bytes32 indexed usernameHash, address indexed from, address indexed to);
    event NameSent(address indexed from, address indexed to, string recipientUsername, uint256 amount);
    event PriceFeedUpdated(address indexed oldFeed, address indexed newFeed);
    event PauseChanged(bool paused);
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event ReservedNameChanged(bytes32 indexed usernameHash, bool reserved);

    modifier onlyOwner() {
        require(msg.sender == owner, "NAME: not owner");
        _;
    }

    modifier whenNotPaused() {
        require(!paused, "NAME: paused");
        _;
    }

    constructor(address initialPriceFeed) {
        require(initialPriceFeed != address(0), "NAME: zero feed");
        owner = msg.sender;
        priceFeed = IPriceFeed(initialPriceFeed);
        totalSupply = INITIAL_SUPPLY;
        balanceOf[address(this)] = INITIAL_SUPPLY;
        emit Transfer(address(0), address(this), INITIAL_SUPPLY);
        emit OwnershipTransferred(address(0), msg.sender);
    }

    /// @notice Register a username for 0.50 USD equivalent in BNB.
    /// @dev One username per wallet in this first version; username transfers move the identity.
    function mintUsername(string calldata username) external payable whenNotPaused {
        require(usernameOf[msg.sender] == bytes32(0), "NAME: wallet already has username");
        bytes32 key = _validateAndHash(username);
        require(_usernameOwner[key] == address(0), "NAME: username unavailable");
        require(!isReserved[key], "NAME: reserved username");

        uint256 fee = mintFeeWei();
        require(msg.value >= fee, "NAME: insufficient mint fee");

        _usernameOwner[key] = msg.sender;
        _usernameText[key] = username;
        usernameOf[msg.sender] = key;

        uint256 reward;
        if (!hasClaimedAirdrop[msg.sender] && airdropIssued + AIRDROP_PER_MINT <= AIRDROP_CAP) {
            hasClaimedAirdrop[msg.sender] = true;
            airdropIssued += AIRDROP_PER_MINT;
            reward = AIRDROP_PER_MINT;
            _move(address(this), msg.sender, reward);
        }

        if (msg.value > fee) {
            (bool refunded,) = payable(msg.sender).call{value: msg.value - fee}("");
            require(refunded, "NAME: refund failed");
        }

        emit UsernameMinted(msg.sender, key, username, fee);
    }

    /// @notice Transfer your username identity to another wallet.
    function transferUsername(address to) external whenNotPaused {
        require(to != address(0), "NAME: zero recipient");
        bytes32 key = usernameOf[msg.sender];
        require(key != bytes32(0), "NAME: no username");
        require(usernameOf[to] == bytes32(0), "NAME: recipient already has username");
        require(_usernameOwner[key] == msg.sender, "NAME: inconsistent owner");

        delete usernameOf[msg.sender];
        usernameOf[to] = key;
        _usernameOwner[key] = to;
        emit UsernameTransferred(key, msg.sender, to);
    }

    /// @notice Send NAME tokens to the current owner of a username.
    function sendNameToUsername(string calldata username, uint256 amount) external whenNotPaused {
        bytes32 key = _validateAndHash(username);
        address recipient = _usernameOwner[key];
        require(recipient != address(0), "NAME: unknown username");
        _move(msg.sender, recipient, amount);
        emit NameSent(msg.sender, recipient, _usernameText[key], amount);
    }

    /// @notice Transfer NAME tokens by wallet address.
    function transferName(address to, uint256 amount) external whenNotPaused {
        _move(msg.sender, to, amount);
    }

    function usernameOwner(string calldata username) external view returns (address) {
        return _usernameOwner[keccak256(bytes(_normalize(username)))];
    }

    function usernameOfAddress(address account) external view returns (string memory) {
        return _usernameText[usernameOf[account]];
    }

    /// @notice Current 0.50 USD mint price expressed in wei.
    function mintFeeWei() public view returns (uint256) {
        (, int256 answer,, uint256 updatedAt,) = priceFeed.latestRoundData();
        require(answer > 0, "NAME: invalid oracle price");
        require(updatedAt != 0 && block.timestamp - updatedAt <= MAX_PRICE_AGE, "NAME: stale oracle");
        uint8 feedDecimals = priceFeed.decimals();
        require(feedDecimals <= 18, "NAME: unsupported oracle decimals");
        // 50 cents = 0.5 USD. Oracle answer is USD per BNB scaled by 10**feedDecimals.
        return (uint256(50) * 1e16 * (10 ** feedDecimals) + uint256(answer) - 1) / uint256(answer);
    }

    function setPriceFeed(address newFeed) external onlyOwner {
        require(newFeed != address(0), "NAME: zero feed");
        address old = address(priceFeed);
        priceFeed = IPriceFeed(newFeed);
        emit PriceFeedUpdated(old, newFeed);
    }

    function setReservedName(string calldata username, bool reserved) external onlyOwner {
        bytes32 key = _validateAndHash(username);
        require(_usernameOwner[key] == address(0), "NAME: already minted");
        isReserved[key] = reserved;
        emit ReservedNameChanged(key, reserved);
    }

    function setPaused(bool value) external onlyOwner {
        paused = value;
        emit PauseChanged(value);
    }

    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "NAME: zero owner");
        address old = owner;
        owner = newOwner;
        emit OwnershipTransferred(old, newOwner);
    }

    function withdrawBNB(address payable to, uint256 amount) external onlyOwner {
        require(to != address(0), "NAME: zero recipient");
        require(amount <= address(this).balance, "NAME: insufficient BNB");
        (bool ok,) = to.call{value: amount}("");
        require(ok, "NAME: withdrawal failed");
    }

    function _move(address from, address to, uint256 amount) internal {
        require(to != address(0), "NAME: zero recipient");
        require(balanceOf[from] >= amount, "NAME: insufficient balance");
        unchecked {
            balanceOf[from] -= amount;
            balanceOf[to] += amount;
        }
        emit Transfer(from, to, amount);
    }

    function _validateAndHash(string calldata username) internal pure returns (bytes32) {
        string memory normalized = _normalize(username);
        bytes memory raw = bytes(normalized);
        require(raw.length >= MIN_USERNAME_LENGTH && raw.length <= MAX_USERNAME_LENGTH, "NAME: invalid length");
        for (uint256 i; i < raw.length; ++i) {
            bytes1 c = raw[i];
            bool valid = (c >= 0x61 && c <= 0x7a) || (c >= 0x30 && c <= 0x39) || c == 0x5f;
            require(valid, "NAME: use a-z, 0-9, underscore");
        }
        return keccak256(raw);
    }

    function _normalize(string memory input) internal pure returns (string memory) {
        bytes memory data = bytes(input);
        bytes memory out = new bytes(data.length);
        for (uint256 i; i < data.length; ++i) {
            uint8 c = uint8(data[i]);
            if (c >= 65 && c <= 90) c += 32;
            out[i] = bytes1(c);
        }
        return string(out);
    }

    receive() external payable {
        revert("NAME: use mintUsername");
    }
}
