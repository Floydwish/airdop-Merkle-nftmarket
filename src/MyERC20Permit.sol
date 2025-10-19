// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Permit.sol";

// 支持 Permit (EIP-2612) 的 ERC20 代币
// 继承 OpenZeppelin 的 ERC20Permit: 无需自己实现签名验证逻辑
contract MyERC20Permit is ERC20, ERC20Permit {
    constructor(
        string memory name,
        string memory symbol,
        uint256 initialSupply
    ) ERC20(name, symbol) ERC20Permit(name) {
        // 初始供应量给部署者
        _mint(msg.sender, initialSupply);
    }
    
    // mint 函数（仅用于测试）
    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }
}

