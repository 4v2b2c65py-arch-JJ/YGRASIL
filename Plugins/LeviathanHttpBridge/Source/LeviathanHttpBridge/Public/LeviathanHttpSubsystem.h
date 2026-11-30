#pragma once

#include "CoreMinimal.h"
#include "Subsystems/GameInstanceSubsystem.h"
#include "LeviathanHttpSubsystem.generated.h"

DECLARE_DYNAMIC_MULTICAST_DELEGATE_FiveParams(
    FLeviathanHttpRequestCompleted,
    FGuid, RequestId,
    FName, RouteKey,
    bool, bTransportSucceeded,
    int32, HttpStatusCode,
    const FString&, ResponseBody);

UCLASS()
class LEVIATHANHTTPBRIDGE_API ULeviathanHttpSubsystem : public UGameInstanceSubsystem
{
    GENERATED_BODY()

public:
    UPROPERTY(BlueprintAssignable, Category="Leviathan HTTP")
    FLeviathanHttpRequestCompleted OnRequestCompleted;

    UFUNCTION(BlueprintCallable, Category="Leviathan HTTP")
    bool SendConfiguredRequest(FName RouteKey, const FString& Verb, const FString& ContentType, const FString& Body);
};