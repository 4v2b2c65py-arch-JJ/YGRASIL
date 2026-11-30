using UnrealBuildTool;

public class LeviathanHttpBridge : ModuleRules
{
    public LeviathanHttpBridge(ReadOnlyTargetRules Target) : base(Target)
    {
        PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;

        PublicDependencyModuleNames.AddRange(new string[]
        {
            "Core",
            "CoreUObject",
            "DeveloperSettings",
            "Engine"
        });

        PrivateDependencyModuleNames.Add("HTTP");
    }
}