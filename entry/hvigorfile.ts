import { hapTasks, OhosHapContext, OhosPluginId } from '@ohos/hvigor-ohos-plugin';
import { hvigor, HvigorNode, HvigorPlugin } from '@ohos/hvigor';
import * as fs from 'fs';
import * as path from 'path';

function stripDemoDataOnReleasePlugin(): HvigorPlugin {
  return {
    pluginId: 'stripDemoDataOnReleasePlugin',
    apply(node: HvigorNode): void {
      hvigor.nodesEvaluated(() => {
        const hapContext = node.getContext(OhosPluginId.OHOS_HAP_PLUGIN) as OhosHapContext | undefined;
        const buildMode = hvigor.getParameter().getExtParam('buildMode') || 'debug';
        if (buildMode !== 'release' || !hapContext) {
          return;
        }
        hapContext.targets((target) => {
          const targetName = target.getTargetName();
          const packageTask = node.getTaskByName(`${targetName}@PackageHap`);
          if (!packageTask) {
            return;
          }
          const stripTaskName = `${targetName}@StripDemoSeedForRelease`;
          node.registerTask({
            name: stripTaskName,
            run: () => {
              const buildRoot = path.join(node.getNodePath(), 'build');
              const removeMatchingDemoFiles = (dirPath: string): void => {
                if (!fs.existsSync(dirPath)) {
                  return;
                }
                const entries = fs.readdirSync(dirPath, { withFileTypes: true });
                for (const entry of entries) {
                  const full = path.join(dirPath, entry.name);
                  if (entry.isDirectory()) {
                    removeMatchingDemoFiles(full);
                  } else if (entry.name === 'demo_seed.json') {
                    fs.unlinkSync(full);
                    console.log(`[Pomodoro] Release build: stripped demo data asset -> ${full}`);
                  }
                }
              };
              removeMatchingDemoFiles(buildRoot);
            },
            dependencies: [`${targetName}@CompileResource`],
            postDependencies: [`${targetName}@PackageHap`]
          });
        });
      });
    }
  };
}

export default {
  system: hapTasks,
  plugins: [stripDemoDataOnReleasePlugin()]
};
