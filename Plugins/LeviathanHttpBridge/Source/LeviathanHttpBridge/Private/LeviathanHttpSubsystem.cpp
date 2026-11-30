#include "LeviathanHttpSubsystem.h"

#include "HttpModule.h"
#include "Interfaces/IHttpRequest.h"
#include "Interfaces/IHttpResponse.h"
#include "LeviathanHttpSettings.h"

bool ULeviathanHttpSubsystem::SendConfiguredRequest(
    const FName RouteKey,
    const FString& Verb,
    const FString& ContentType,
    const FString& Body)
{
    const ULeviathanHttpSettings* Settings = GetDefault<ULeviathanHttpSettings>();
    const FString* Route = Settings->Routes.Find(RouteKey);
    const FGuid RequestId = FGuid::NewGuid();

    if (Settings->BaseUrl.IsEmpty() || Route == nullptr || Route->IsEmpty() || Verb.IsEmpty())
    {
        OnRequestCompleted.Broadcast(RequestId, RouteKey, false, 0, TEXT("Base URL, route, and HTTP verb must be configured."));
        return false;
    }

    FString BaseUrl = Settings->BaseUrl;
    BaseUrl.TrimStartAndEndInline();
    while (BaseUrl.EndsWith(TEXT("/")))
    {
        BaseUrl.LeftChopInline(1);
    }

    FString RoutePath = *Route;
    RoutePath.TrimStartAndEndInline();
    while (RoutePath.StartsWith(TEXT("/")))
    {
        RoutePath.RightChopInline(1);
    }

    const FString Url = FString::Printf(TEXT("%s/%s"), *BaseUrl, *RoutePath);
    const TSharedRef<IHttpRequest, ESPMode::ThreadSafe> Request = FHttpModule::Get().CreateRequest();
    Request->SetURL(Url);
    Request->SetVerb(Verb.TrimStartAndEnd());
    Request->SetTimeout(FMath::Max(Settings->TimeoutSeconds, 1.0f));

    if (!ContentType.IsEmpty())
    {
        Request->SetHeader(TEXT("Content-Type"), ContentType);
    }
    if (!Body.IsEmpty())
    {
        Request->SetContentAsString(Body);
    }

    const TWeakObjectPtr<ULeviathanHttpSubsystem> WeakThis(this);
    Request->OnProcessRequestComplete().BindLambda(
        [WeakThis, RequestId, RouteKey](FHttpRequestPtr CompletedRequest, FHttpResponsePtr Response, const bool bWasSuccessful)
        {
            if (!WeakThis.IsValid())
            {
                return;
            }

            const int32 StatusCode = Response.IsValid() ? Response->GetResponseCode() : 0;
            const FString ResponseBody = Response.IsValid() ? Response->GetContentAsString() : FString();
            WeakThis->OnRequestCompleted.Broadcast(RequestId, RouteKey, bWasSuccessful, StatusCode, ResponseBody);
        });

    if (!Request->ProcessRequest())
    {
        OnRequestCompleted.Broadcast(RequestId, RouteKey, false, 0, TEXT("The HTTP request could not be started."));
        return false;
    }

    return true;
}