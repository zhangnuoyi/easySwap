"use client";
import { CollectionsTable } from "@/components/collections-table";
import collectionApi from "@/api/collections";
import portfolioApi from "@/api/portfolio";
import { useEffect, useState } from "react";
import { useGlobalState } from "@/hooks/useGlobalState";
import { useAccount } from "wagmi";

type CollectionsProps = {
  type: string;
};

export default function Collections({ type }: CollectionsProps) {
  const [collections, setCollections] = useState<any[]>([]);
  const [loading, setLoading] = useState(false);
  const { state, setState } = useGlobalState();
  const { address } = useAccount();

  useEffect(() => {
    if (address) {
      setState({ walletAddress: address as string });
    }
  }, [address]);

  async function fetchCollections() {
    setLoading(true);
     
    try {
      if (type == "trending") {
        const res = await collectionApi.GetCollections({
          limit: 10,
          range: "1d",
        });
        // @ts-ignore
        setCollections(res?.result || []);
      } else {
        // 只有当钱包地址存在时才调用需要用户地址的API
        if (state.walletAddress && state.walletAddress !== "") {
          const res = await portfolioApi.GetPortfolio({
            filters: {
              user_addresses: [state.walletAddress],
            },
          });
          // @ts-ignore
          setCollections(res?.result?.collection_info || []);
        } else {
          console.log("钱包地址为空，不加载用户集合数据");
          setCollections([]);
        }
      }
    } catch (error) {
      console.log("API请求失败，使用模拟数据:", error);
      // 提供模拟数据以便调试
      const mockCollections = [
        {
          address: "0x742d35Cc6634C0532925a3b8142bE875456593a4",
          name: "Sepolia Test Collection",
          symbol: "STC",
          floor_price: "0.01",
          volume: "10.5",
          sales: 150,
          image_uri: "https://via.placeholder.com/100",
          items: 1000,
          owners: 500
        },
        {
          address: "0x1234567890123456789012345678901234567890",
          name: "Another Collection",
          symbol: "AC",
          floor_price: "0.02",
          volume: "20.7",
          sales: 200,
          image_uri: "https://via.placeholder.com/100",
          items: 2000,
          owners: 800
        }
      ];
      
      // 根据类型返回不同的模拟数据
      if (type !== "trending") {
        setCollections([]); // 非trending类型显示空数据
      } else {
        setCollections(mockCollections);
      }
    }
    
    setLoading(false);
  }

  useEffect(() => {
    fetchCollections();
  }, [type, state.walletAddress]);

  return (
    <div>
      <CollectionsTable collections={collections} loading={loading} />
    </div>
  );
}
