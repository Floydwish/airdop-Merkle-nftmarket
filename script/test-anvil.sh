#!/bin/bash

# 颜色输出
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}=== Anvil 本地测试 ===${NC}\n"

# 1. 检查 Anvil 是否运行
if ! curl -s http://localhost:8545 > /dev/null 2>&1; then
    echo "❌ Anvil 未运行！"
    echo "请在另一个终端运行: anvil"
    exit 1
fi

echo -e "${GREEN}✅ Anvil 已运行${NC}\n"

# 2. 部署合约
echo -e "${BLUE}📦 部署合约...${NC}"
forge script script/Deploy.s.sol \
    --rpc-url http://localhost:8545 \
    --broadcast \
    --private-key 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80

if [ $? -ne 0 ]; then
    echo "❌ 部署失败"
    exit 1
fi

echo -e "\n${GREEN}✅ 部署成功！${NC}"
echo -e "\n${BLUE}📝 合约地址已保存在 broadcast/Deploy.s.sol/31337/run-latest.json${NC}"
echo -e "\n${GREEN}🎉 测试完成！${NC}"