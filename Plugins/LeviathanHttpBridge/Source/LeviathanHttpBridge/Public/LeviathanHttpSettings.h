#pragma once

#include "CoreMinimal.h"
#include "Engine/DeveloperSettings.h"
#include "LeviathanHttpSettings.generated.h"

UCLASS(Config=Game, DefaultConfig, meta=(DisplayName="Leviathan HTTP"))
class LEVIATHANHTTPBRIDGE_API ULeviathanHttpSettings : public UDeveloperSettings
{
    GENERATED_BODY()

public:
    UPROPERTY(Config, EditAnywhere, Category="Connection")
    FString BaseUrl;

    UPROPERTY(Config, EditAnywhere, Category="Connection")
    TMap<FName, FString> Routes;

    UPROPERTY(Config, EditAnywhere, Category="Connection", meta=(ClampMin="1.0"))
    float TimeoutSeconds = 30.0f;
};