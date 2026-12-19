// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

/// A plain ERC-20. The whole supply is minted once, to one address, when the token is created.
/// There is no owner, no later minting, no fee on transfers, no pause and no blacklist.
/// A holder can burn his own tokens. Nothing else is in here.
contract PlainToken {
    string public name;
    string public symbol;
    uint8 public immutable decimals;
    uint256 public totalSupply;
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);

    constructor(string memory name_, string memory symbol_, uint8 decimals_, uint256 supply_, address to_) {
        name = name_;
        symbol = symbol_;
        decimals = decimals_;
        totalSupply = supply_;
        balanceOf[to_] = supply_;
        emit Transfer(address(0), to_, supply_);
    }

    function approve(address spender, uint256 value) external returns (bool) {
        allowance[msg.sender][spender] = value;
        emit Approval(msg.sender, spender, value);
        return true;
    }

    function transfer(address to, uint256 value) external returns (bool) {
        _move(msg.sender, to, value);
        return true;
    }

    function transferFrom(address from, address to, uint256 value) external returns (bool) {
        uint256 a = allowance[from][msg.sender];
        if (a != type(uint256).max) {
            require(a >= value, "allowance");
            unchecked { allowance[from][msg.sender] = a - value; }
        }
        _move(from, to, value);
        return true;
    }

    function burn(uint256 value) external {
        uint256 b = balanceOf[msg.sender];
        require(b >= value, "balance");
        unchecked { balanceOf[msg.sender] = b - value; totalSupply -= value; }
        emit Transfer(msg.sender, address(0), value);
    }

    function _move(address from, address to, uint256 value) private {
        require(to != address(0), "to zero");
        uint256 b = balanceOf[from];
        require(b >= value, "balance");
        unchecked { balanceOf[from] = b - value; balanceOf[to] += value; }
        emit Transfer(from, to, value);
    }
}

/// Creates PlainToken contracts for a flat fee in ETH. The fee goes straight to feeTo in the same transaction;
/// this contract never holds money. The owner can change the fee (never above MAX_FEE) and where it goes - nothing else.
/// The owner has no power over the tokens that were created.
contract PlainTokenFactory {
    uint256 public constant MAX_FEE = 0.02 ether;
    address public owner;
    address public pendingOwner;
    address payable public feeTo;
    uint256 public fee;
    uint256 public count;

    event Created(address indexed token, address indexed creator, address indexed to, string name, string symbol, uint8 decimals, uint256 supply, uint256 feePaid);
    event FeeSet(uint256 fee);
    event FeeToSet(address feeTo);
    event OwnerSet(address owner);

    constructor(address owner_, address payable feeTo_, uint256 fee_) {
        require(owner_ != address(0) && feeTo_ != address(0) && fee_ <= MAX_FEE, "args");
        owner = owner_;
        feeTo = feeTo_;
        fee = fee_;
    }

    /// supply_ is in the token's smallest units (the site multiplies by 10 ** decimals).
    function create(string calldata name_, string calldata symbol_, uint8 decimals_, uint256 supply_, address to_) external payable returns (address token) {
        require(msg.value == fee, "fee");
        uint256 n = bytes(name_).length;
        uint256 s = bytes(symbol_).length;
        require(n > 0 && n <= 64 && s > 0 && s <= 16, "name");
        require(decimals_ <= 18 && supply_ > 0 && to_ != address(0), "args");
        token = address(new PlainToken(name_, symbol_, decimals_, supply_, to_));
        unchecked { ++count; }
        emit Created(token, msg.sender, to_, name_, symbol_, decimals_, supply_, msg.value);
        if (msg.value > 0) {
            (bool ok, ) = feeTo.call{value: msg.value}("");
            require(ok, "fee transfer");
        }
    }

    function setFee(uint256 fee_) external {
        require(msg.sender == owner, "owner");
        require(fee_ <= MAX_FEE, "max");
        fee = fee_;
        emit FeeSet(fee_);
    }

    function setFeeTo(address payable feeTo_) external {
        require(msg.sender == owner, "owner");
        require(feeTo_ != address(0), "zero");
        feeTo = feeTo_;
        emit FeeToSet(feeTo_);
    }

    function transferOwnership(address next) external {
        require(msg.sender == owner, "owner");
        pendingOwner = next;
    }

    function acceptOwnership() external {
        require(msg.sender == pendingOwner, "pending");
        owner = msg.sender;
        pendingOwner = address(0);
        emit OwnerSet(msg.sender);
    }
}
