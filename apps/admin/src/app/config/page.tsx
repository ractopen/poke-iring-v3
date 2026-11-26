import { ConfigWorkspace } from "@/features/config/components/config-workspace";
import { getAppConfigData } from "@/lib/admin/v3-store";

export const dynamic = "force-dynamic";

export default async function ConfigPage() {
  const data = await getAppConfigData();
  return <ConfigWorkspace dryRun={data.dryRun} initialConfig={data.config} />;
}
