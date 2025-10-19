# AirdropMerkleNFTMarket

> 基于 Merkle Tree 白名单的 NFT 市场，支持 Permit 授权和 Multicall 批量操作

---

## 🎬 实际项目主流程

### 阶段 1️⃣：项目方准备（一次性）

```
1. 开发智能合约
   ├─ MyERC20Permit.sol (代币)
   ├─ MyNFT.sol (NFT)
   └─ AirdropMerkleNFTMarket.sol (市场)

2. 收集白名单地址
   └─ ["0xf39F...", "0x7099...", "0x3C44..."]

3. 生成 Merkle Tree
   ├─ 运行: npm run generate-merkle
   └─ 获得: Merkle Root

4. 部署合约到链上
   └─ Market 构造函数传入 Merkle Root

5. 部署前端 + 后端
   ├─ 前端: https://nft-market.com
   └─ 后端 API: /api/proof/{address}
```

### 阶段 2️⃣：项目方上架 NFT

```
1. Mint NFT
   └─ nft.mint(项目方)

2. 授权 NFT
   └─ nft.approve(market, tokenId)

3. 上架 NFT
   └─ market.listNFT(nft, tokenId, 100 ether, token)
```

### 阶段 3️⃣：用户购买（核心流程）

```
用户操作              前端自动处理                   合约/链上
────────────────────────────────────────────────────────────

1. 打开网站         加载 NFT 列表
   ↓                market.getListing()
   
2. 连接钱包         获取用户地址
   ↓                调用后端: /api/proof/地址
   ↓                返回 Merkle Proof
   
3. 浏览 NFT         显示价格
   原价: 100 ETH    白名单价: 50 ETH ⭐
   ↓
   
4. 点击"购买"       === 前端自动生成参数 ===
                    A. 读取 nonce, deadline
                    B. 构建 EIP-712 签名数据
   ↓
   
5. 签名授权         C. 用户签名 → (v, r, s)
   [确认] ←         D. 编码 permitPrePay
                    E. 编码 claimNFT
                    F. 组合 multicall
   ↓
   
6. 确认交易         发送交易:
   [确认] ←         market.multicall(calls)
                                          ↓
                                    合约执行:
                                    1. permitPrePay (授权)
                                    2. claimNFT (验证+转账)
   ↓                                      ↓
   
7. 购买成功 🎉                      NFT 到账 ✅
```

**用户只需：连接钱包 → 签名 → 确认 → 完成！**

---

## 🎯 项目简介

这是一个结合了以下技术的 NFT 市场合约：
- **Merkle Tree 白名单验证** - 白名单用户享受 50% 折扣
- **EIP-2612 Permit 授权** - 无需提前 approve，节省 gas
- **Multicall (delegatecall)** - 一次交易完成 permit + 购买

## ✨ 核心特性

- ✅ 白名单用户购买 NFT 享受 **50% 折扣**
- ✅ 使用 **Permit** 签名授权，无需单独 approve
- ✅ **Multicall** 一次性完成授权和购买
- ✅ 防止重复领取
- ✅ 完整的权限控制和安全检查

## 📊 测试结果

```
✅ 16/16 测试通过
🎯 100% 功能覆盖
⚡ Gas 优化完成
```

## 🚀 快速开始

### 1. 安装依赖

```bash
# Foundry 依赖
forge install

# Node.js 依赖
npm install
```

### 2. 生成 Merkle Tree

```bash
npm run generate-merkle
```

### 3. 运行测试

```bash
# 运行所有测试
forge test

# 查看详细输出
forge test -vv

# 生成 Gas 报告
forge test --gas-report
```

## 📁 项目结构

```
├── src/
│   ├── AirdopMerkleNFTMarket.sol   # 核心市场合约
│   ├── MyERC20Permit.sol            # 支持 Permit 的 ERC20
│   └── MyNFT.sol                    # ERC721 NFT
├── test/
│   └── AirdropMerkleNFTMarket.t.sol # 测试合约 (16 个测试)
├── script/
│   └── generateMerkleTree.ts        # Merkle 树生成脚本
└── merkle/
    ├── whitelist.json               # 白名单数据 + Proofs
    └── root.json                    # Merkle Root
```

## 💡 使用示例

### 卖家上架 NFT

```solidity
// 1. 授权 NFT
nft.approve(address(market), tokenId);

// 2. 上架
market.listNFT(
    address(nft),
    tokenId,
    100 ether,  // 原价
    address(token)
);
```

### 白名单买家购买 (使用 Multicall)

```solidity
// 1. 准备 Permit 签名
bytes32 permitHash = _getPermitHash(buyer, market, 50 ether, nonce, deadline);
(uint8 v, bytes32 r, bytes32 s) = sign(privateKey, permitHash);

// 2. 构建 Multicall
bytes[] memory calls = new bytes[](2);
calls[0] = abi.encodeWithSelector(
    market.permitPrePay.selector,
    address(token), 50 ether, deadline, v, r, s
);
calls[1] = abi.encodeWithSelector(
    market.claimNFT.selector,
    address(nft), tokenId, merkleProof
);

// 3. 一次性执行
market.multicall(calls);
// ✅ 买家支付 50 ether (50% 折扣)
// ✅ 买家获得 NFT
```

## 🔒 安全特性

- ✅ Merkle 白名单验证
- ✅ 防重复领取机制
- ✅ 权限控制 (所有者、卖家)
- ✅ CEI 模式 (Checks-Effects-Interactions)
- ✅ Permit 签名验证 (EIP-2612)
- ✅ Deadline 时效检查

## 📈 Gas 消耗

| 操作 | Gas 消耗 |
|------|---------|
| 部署 Market | ~2,129,201 |
| 上架 NFT | ~134,908 |
| Permit + Claim (Multicall) | ~424,262 |
| 取消上架 | ~65,516 |

## 🧪 测试覆盖

### 基础功能 (10 个测试)
- NFT 上架/取消
- 白名单购买
- 权限验证
- 边界情况

### Multicall 功能 (6 个测试)
- Permit + Claim 组合
- 不同买家
- 仅 Permit
- 无效签名/过期 deadline
- 批量操作

## 🌳 Merkle Tree

**Merkle Root**: `0xb9ac5cde92a3e6887251d664acbe25fe3cd2f44d96a3e88e5371d01e12611a4f`

**白名单地址**:
- `0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266`
- `0x70997970C51812dc3A010C7d01b50e0d17dc79C8`
- `0x3C44CdDdB6a900fa2b585dd299e03d12FA4293BC`
- `0x25f0e8D1f862a28Ed75d09C0aA27014b173d83f3`
- `0x7E02b21eFed09a6B14EDb17602510bF9FC8178e5`

## 📚 技术栈

- **Solidity** ^0.8.20
- **Foundry** - 开发框架
- **OpenZeppelin** - 标准合约库
- **TypeScript** - Merkle Tree 生成
- **merkletreejs** - Merkle Tree 库
- **viem** - 以太坊工具库

## 📖 文档

- [FINAL_REPORT.md](./FINAL_REPORT.md) - 完整项目报告
- [TEST_RESULTS.md](./TEST_RESULTS.md) - 测试结果详情

## 🎓 学习要点

1. **Merkle Tree 白名单** - 高效的链上验证
2. **EIP-2612 Permit** - 无需 approve 的授权方式
3. **Multicall (delegatecall)** - 批量操作的正确实现
4. **Gas 优化** - immutable, unchecked, encodePacked
5. **测试驱动开发** - 完整的测试覆盖

## 📄 License

MIT

