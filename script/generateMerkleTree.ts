import { keccak256, encodePacked } from 'viem';
import { MerkleTree } from 'merkletreejs';
import * as fs from 'fs';
import * as path from 'path';

// 白名单地址列表（测试用）
const whitelist = [
  "0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266", // Anvil 默认账户 0
  "0x70997970C51812dc3A010C7d01b50e0d17dc79C8", // Anvil 默认账户 1
  "0x3C44CdDdB6a900fa2b585dd299e03d12FA4293BC", // Anvil 默认账户 2
  "0x25f0e8D1f862a28Ed75d09C0aA27014b173d83f3", // 测试账户 1
  "0x7E02b21eFed09a6B14EDb17602510bF9FC8178e5", // 测试账户 2
];

interface MerkleData {
  root: string;
  proofs: {
    [address: string]: string[];
  };
}

function generateMerkleTree(): MerkleData {
  console.log("🌳 生成 Merkle Tree...\n");
  
  // 1. 生成 leaves（与合约中 keccak256(abi.encodePacked(address)) 一致）
  const leaves = whitelist.map((address) => {
    const leaf = keccak256(encodePacked(["address"], [address as `0x${string}`]));
    console.log(`地址: ${address}`);
    console.log(`Leaf: ${leaf}\n`);
    return leaf;
  });

  // 2. 构建 Merkle Tree（需要排序以保证一致性）
  const merkleTree = new MerkleTree(leaves, keccak256, { 
    sortPairs: true,
    sortLeaves: true
  });

  // 3. 获取 Merkle Root
  const root = merkleTree.getHexRoot();
  console.log(`📌 Merkle Root: ${root}\n`);

  // 4. 为每个地址生成 proof
  const proofs: { [address: string]: string[] } = {};
  
  whitelist.forEach((address, index) => {
    const leaf = leaves[index];
    const proof = merkleTree.getHexProof(leaf);
    proofs[address] = proof;
    
    console.log(`✅ 地址 ${address} 的 Proof:`);
    proof.forEach((p, i) => console.log(`   [${i}]: ${p}`));
    console.log();
  });

  // 5. 验证所有 proofs
  console.log("🔍 验证所有 Proofs...");
  let allValid = true;
  whitelist.forEach((address, index) => {
    const leaf = leaves[index];
    const proof = proofs[address];
    const isValid = merkleTree.verify(proof, leaf, root);
    console.log(`   ${address}: ${isValid ? '✓' : '✗'}`);
    if (!isValid) allValid = false;
  });
  
  if (allValid) {
    console.log("\n✨ 所有 Proofs 验证通过！\n");
  } else {
    console.error("\n❌ 部分 Proofs 验证失败！\n");
  }

  return { root, proofs };
}

// 主函数
function main() {
  const merkleData = generateMerkleTree();

  // 保存到 JSON 文件
  const outputDir = path.join(__dirname, '../merkle');
  if (!fs.existsSync(outputDir)) {
    fs.mkdirSync(outputDir, { recursive: true });
  }

  const outputPath = path.join(outputDir, 'whitelist.json');
  fs.writeFileSync(
    outputPath,
    JSON.stringify(merkleData, null, 2),
    'utf-8'
  );

  console.log(`💾 Merkle 数据已保存到: ${outputPath}`);
  
  // 同时生成一个简化版本（只包含 root，用于合约部署）
  const deployPath = path.join(outputDir, 'root.json');
  fs.writeFileSync(
    deployPath,
    JSON.stringify({ merkleRoot: merkleData.root }, null, 2),
    'utf-8'
  );
  
  console.log(`💾 Merkle Root 已保存到: ${deployPath}`);
}

// 执行
main();