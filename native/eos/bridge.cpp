// Original glue around the official Epic Online Services C SDK.
// No Epic headers or binaries are distributed in this repository.
#include "eos_sdk.h"
#include "eos_connect.h"
#include "eos_lobby.h"
#include "eos_p2p.h"
#include <algorithm>
#include <cstring>
#include <cstdio>
#include <deque>
#include <map>
#include <set>
#include <string>
#include <thread>
#include <functional>
#include <future>
#include <mutex>
#include <condition_variable>
#include <type_traits>

#define API extern "C" __attribute__((visibility("default")))
namespace {
EOS_HPlatform platform = nullptr;
EOS_HConnect connectHandle = nullptr;
EOS_HLobby lobby = nullptr;
EOS_HP2P p2p = nullptr;
EOS_ProductUserId user = nullptr;
EOS_HLobbySearch search = nullptr;
EOS_P2P_SocketId socketId{};
EOS_NotificationId incoming = EOS_INVALID_NOTIFICATIONID, expiration = EOS_INVALID_NOTIFICATIONID;
bool initialized = false, owning = false, leaving = false;
std::string room, hostName, roomCode, game, visibility, joiningHost, lastEvent;
std::deque<std::string> events;
struct Offer { EOS_HLobbyDetails details; std::string owner; };
std::map<std::string, Offer> offers;

std::string quote(const std::string& s) {
  std::string out = "\"";
  for (unsigned char c : s) {
    if(c=='"' || c=='\\') {out+='\\';out+=c;}
    else if(c>=32) out+=c;
    else {char b[7]; snprintf(b,sizeof(b),"\\u%04x",c);out+=b;}
  }
  return out+"\"";
}
void push(std::string s) { if(events.size()<256) events.push_back(std::move(s)); }
void ok(const char* op, const std::string& extra="") {
  push("{\"type\":\"ok\",\"op\":"+quote(op)+extra+"}");
}
void fail(const char* op, EOS_EResult code) {
  push("{\"type\":\"error\",\"op\":"+quote(op)+",\"reason\":"+quote(EOS_EResult_ToString(code))+"}");
}
std::string id(EOS_ProductUserId u) {
  if (!u) return {};
  char s[EOS_PRODUCTUSERID_MAX_LENGTH+1]={}; int32_t len=sizeof(s);
  return EOS_ProductUserId_ToString(u,s,&len)==EOS_Success ? s : "";
}
void clearSearch() {
  for(auto& x:offers) EOS_LobbyDetails_Release(x.second.details);
  offers.clear();
  if(search){EOS_LobbySearch_Release(search);search=nullptr;}
}
bool member(EOS_ProductUserId peer) {
  if(room.empty()||!user)return false;
  EOS_Lobby_CopyLobbyDetailsHandleOptions opt{};
  opt.ApiVersion=EOS_LOBBY_COPYLOBBYDETAILSHANDLE_API_LATEST;opt.LobbyId=room.c_str();opt.LocalUserId=user;
  EOS_HLobbyDetails d=nullptr;
  if(EOS_Lobby_CopyLobbyDetailsHandle(lobby,&opt,&d)!=EOS_Success)return false;
  EOS_LobbyDetails_GetMemberCountOptions count{};count.ApiVersion=EOS_LOBBYDETAILS_GETMEMBERCOUNT_API_LATEST;
  EOS_LobbyDetails_GetMemberByIndexOptions get{};get.ApiVersion=EOS_LOBBYDETAILS_GETMEMBERBYINDEX_API_LATEST;
  bool found=false;
  for(uint32_t i=0;i<EOS_LobbyDetails_GetMemberCount(d,&count);i++){
    get.MemberIndex=i;
    if(id(EOS_LobbyDetails_GetMemberByIndex(d,&get))==id(peer)){found=true;break;}
  }
  EOS_LobbyDetails_Release(d);return found;
}
void login();
void authExpired(const EOS_Connect_AuthExpirationCallbackInfo*) {login();}
void loggedIn(EOS_ProductUserId uid) {
  if(user) { user=uid; return; }
  user=uid;
  socketId.ApiVersion=EOS_P2P_SOCKETID_API_LATEST;
  std::strncpy(socketId.SocketName,"PuzmoriV1",sizeof(socketId.SocketName)-1);
  EOS_P2P_AddNotifyPeerConnectionRequestOptions notify{};
  notify.ApiVersion=EOS_P2P_ADDNOTIFYPEERCONNECTIONREQUEST_API_LATEST;notify.LocalUserId=user;notify.SocketId=&socketId;
  incoming=EOS_P2P_AddNotifyPeerConnectionRequest(p2p,&notify,nullptr,[](const EOS_P2P_OnIncomingConnectionRequestInfo* info){
    if(!member(info->RemoteUserId))return;
    EOS_P2P_AcceptConnectionOptions a{};a.ApiVersion=EOS_P2P_ACCEPTCONNECTION_API_LATEST;
    a.LocalUserId=user;a.RemoteUserId=info->RemoteUserId;a.SocketId=info->SocketId;
    EOS_P2P_AcceptConnection(p2p,&a);
  });
  EOS_P2P_SetRelayControlOptions relay{};relay.ApiVersion=EOS_P2P_SETRELAYCONTROL_API_LATEST;relay.RelayControl=EOS_RC_AllowRelays;
  EOS_P2P_SetRelayControl(p2p,&relay);
  EOS_Connect_AddNotifyAuthExpirationOptions exp{};exp.ApiVersion=EOS_CONNECT_ADDNOTIFYAUTHEXPIRATION_API_LATEST;
  expiration=EOS_Connect_AddNotifyAuthExpiration(connectHandle,&exp,nullptr,authExpired);
  ok("login");
}
void login() {
  EOS_Connect_Credentials credentials{};
  credentials.ApiVersion=EOS_CONNECT_CREDENTIALS_API_LATEST;credentials.Type=EOS_ECT_DEVICEID_ACCESS_TOKEN;
  EOS_Connect_UserLoginInfo info{};info.ApiVersion=EOS_CONNECT_USERLOGININFO_API_LATEST;info.DisplayName="Mori";
  EOS_Connect_LoginOptions options{};options.ApiVersion=EOS_CONNECT_LOGIN_API_LATEST;options.Credentials=&credentials;options.UserLoginInfo=&info;
  EOS_Connect_Login(connectHandle,&options,nullptr,[](const EOS_Connect_LoginCallbackInfo* data){
    if(data->ResultCode==EOS_Success){loggedIn(data->LocalUserId);return;}
    if(data->ResultCode!=EOS_InvalidUser){fail("login",data->ResultCode);return;}
    EOS_Connect_CreateUserOptions create{};create.ApiVersion=EOS_CONNECT_CREATEUSER_API_LATEST;create.ContinuanceToken=data->ContinuanceToken;
    EOS_Connect_CreateUser(connectHandle,&create,nullptr,[](const EOS_Connect_CreateUserCallbackInfo* result){
      if(result->ResultCode==EOS_Success)loggedIn(result->LocalUserId);else fail("login",result->ResultCode);
    });
  });
}
std::string getAttribute(EOS_HLobbyDetails detail,const char* key) {
  EOS_LobbyDetails_CopyAttributeByKeyOptions opt{};opt.ApiVersion=EOS_LOBBYDETAILS_COPYATTRIBUTEBYKEY_API_LATEST;opt.AttrKey=key;
  EOS_Lobby_Attribute* attr=nullptr;
  if(EOS_LobbyDetails_CopyAttributeByKey(detail,&opt,&attr)!=EOS_Success)return {};
  std::string value;
  if(attr && attr->Data && attr->Data->ValueType==EOS_AT_STRING && attr->Data->Value.AsUtf8) value=attr->Data->Value.AsUtf8;
  EOS_Lobby_Attribute_Release(attr);return value;
}
EOS_EResult setAttribute(EOS_HLobbyModification mod,const char* key,const std::string& value){
  EOS_Lobby_AttributeData data{};data.ApiVersion=EOS_LOBBY_ATTRIBUTEDATA_API_LATEST;
  data.Key=key;data.ValueType=EOS_AT_STRING;data.Value.AsUtf8=value.c_str();
  EOS_LobbyModification_AddAttributeOptions add{};add.ApiVersion=EOS_LOBBYMODIFICATION_ADDATTRIBUTE_API_LATEST;
  add.Attribute=&data;add.Visibility=EOS_LAT_PUBLIC;
  return EOS_LobbyModification_AddAttribute(mod,&add);
}
void destroy() {
  if(!platform || room.empty() || leaving || !user){ok("leave");return;}
  leaving=true;
  if(owning) {
    EOS_Lobby_DestroyLobbyOptions opt{};opt.ApiVersion=EOS_LOBBY_DESTROYLOBBY_API_LATEST;opt.LocalUserId=user;opt.LobbyId=room.c_str();
    EOS_Lobby_DestroyLobby(lobby,&opt,nullptr,[](const EOS_Lobby_DestroyLobbyCallbackInfo*){room.clear();leaving=false;ok("leave");});
  }else{
    EOS_Lobby_LeaveLobbyOptions opt{};opt.ApiVersion=EOS_LOBBY_LEAVELOBBY_API_LATEST;opt.LocalUserId=user;opt.LobbyId=room.c_str();
    EOS_Lobby_LeaveLobby(lobby,&opt,nullptr,[](const EOS_Lobby_LeaveLobbyCallbackInfo*){room.clear();leaving=false;ok("leave");});
  }
}
}
static int impl_open(const char* product,const char* sandbox,const char* deployment,const char* client,const char* secret,const char* cache) {
  if(platform)return 0;
  if(!initialized) {
    EOS_InitializeOptions init{};init.ApiVersion=EOS_INITIALIZE_API_LATEST;init.ProductName="Puzmori";init.ProductVersion="1.3";
    auto r=EOS_Initialize(&init);if(r!=EOS_Success && r!=EOS_AlreadyConfigured)return (int)r;
    initialized=true;
  }
  EOS_Platform_Options opts{};opts.ApiVersion=EOS_PLATFORM_OPTIONS_API_LATEST;opts.ProductId=product;opts.SandboxId=sandbox;opts.DeploymentId=deployment;
  opts.ClientCredentials.ClientId=client;opts.ClientCredentials.ClientSecret=secret;opts.CacheDirectory=cache;opts.Flags=EOS_PF_DISABLE_OVERLAY;opts.TickBudgetInMilliseconds=5;
  platform=EOS_Platform_Create(&opts);
  if(!platform)return -1;
  connectHandle=EOS_Platform_GetConnectInterface(platform);lobby=EOS_Platform_GetLobbyInterface(platform);p2p=EOS_Platform_GetP2PInterface(platform);
  EOS_Connect_CreateDeviceIdOptions device{};device.ApiVersion=EOS_CONNECT_CREATEDEVICEID_API_LATEST;device.DeviceModel="Puzmori mobile";
  EOS_Connect_CreateDeviceId(connectHandle,&device,nullptr,[](const EOS_Connect_CreateDeviceIdCallbackInfo* d){
    if(d->ResultCode==EOS_Success||d->ResultCode==EOS_DuplicateNotAllowed)login();else fail("login",d->ResultCode);
  });
  return 0;
}
static void impl_host(const char* name,const char* code,const char* gameId,int publicRoom,int maxMembers) {
  if(!user){fail("host",EOS_InvalidUser);return;}
  owning=true;hostName=name;roomCode=code;game=gameId;visibility=publicRoom?"yes":"no";
  EOS_Lobby_CreateLobbyOptions opt{};opt.ApiVersion=EOS_LOBBY_CREATELOBBY_API_LATEST;opt.LocalUserId=user;opt.MaxLobbyMembers=std::max(2,std::min(4,maxMembers));
  opt.PermissionLevel=EOS_LPL_PUBLICADVERTISED;opt.BucketId="puzmori-v1";opt.bDisableHostMigration=EOS_TRUE;
  EOS_Lobby_CreateLobby(lobby,&opt,nullptr,[](const EOS_Lobby_CreateLobbyCallbackInfo* d){
    if(d->ResultCode!=EOS_Success){fail("host",d->ResultCode);return;}
    room=d->LobbyId;
    EOS_Lobby_UpdateLobbyModificationOptions opts{};opts.ApiVersion=EOS_LOBBY_UPDATELOBBYMODIFICATION_API_LATEST;
    opts.LocalUserId=user;opts.LobbyId=room.c_str();
    EOS_HLobbyModification mod=nullptr;
    auto r=EOS_Lobby_UpdateLobbyModification(lobby,&opts,&mod);
    if(r!=EOS_Success){fail("host",r);return;}
    for(auto entry:std::map<std::string,std::string>{{"PUZ_CODE",roomCode},{"PUZ_NAME",hostName},{"PUZ_GAME",game},{"PUZ_PUBLIC",visibility},{"PUZ_VERSION","1"}}) {
      r=setAttribute(mod,entry.first.c_str(),entry.second);
      if(r!=EOS_Success){EOS_LobbyModification_Release(mod);fail("host",r);return;}
    }
    EOS_Lobby_UpdateLobbyOptions update{};update.ApiVersion=EOS_LOBBY_UPDATELOBBY_API_LATEST;update.LobbyModificationHandle=mod;
    EOS_Lobby_UpdateLobby(lobby,&update,nullptr,[](const EOS_Lobby_UpdateLobbyCallbackInfo* result){
      if(result->ResultCode==EOS_Success)ok("host");else fail("host",result->ResultCode);
    });
    EOS_LobbyModification_Release(mod);
  });
}
static void impl_search(const char* code) {
  if(!user){fail("search",EOS_InvalidUser);return;}
  clearSearch();
  EOS_Lobby_CreateLobbySearchOptions opt{};opt.ApiVersion=EOS_LOBBY_CREATELOBBYSEARCH_API_LATEST;opt.MaxResults=50;
  auto r=EOS_Lobby_CreateLobbySearch(lobby,&opt,&search);
  if(r!=EOS_Success){fail("search",r);return;}
  for(auto attr:std::map<std::string,std::string>{{"PUZ_VERSION","1"},{(*code)?"PUZ_CODE":"PUZ_PUBLIC",(*code)?code:"yes"}}){
    EOS_Lobby_AttributeData data{};data.ApiVersion=EOS_LOBBY_ATTRIBUTEDATA_API_LATEST;data.Key=attr.first.c_str();data.ValueType=EOS_AT_STRING;data.Value.AsUtf8=attr.second.c_str();
    EOS_LobbySearch_SetParameterOptions set{};set.ApiVersion=EOS_LOBBYSEARCH_SETPARAMETER_API_LATEST;set.Parameter=&data;set.ComparisonOp=EOS_CO_EQUAL;
    r=EOS_LobbySearch_SetParameter(search,&set);if(r!=EOS_Success){fail("search",r);return;}
  }
  EOS_LobbySearch_FindOptions find{};find.ApiVersion=EOS_LOBBYSEARCH_FIND_API_LATEST;find.LocalUserId=user;
  EOS_LobbySearch_Find(search,&find,nullptr,[](const EOS_LobbySearch_FindCallbackInfo* d){
    if(d->ResultCode!=EOS_Success){fail("search",d->ResultCode);return;}
    EOS_LobbySearch_GetSearchResultCountOptions count{};count.ApiVersion=EOS_LOBBYSEARCH_GETSEARCHRESULTCOUNT_API_LATEST;
    std::string json="[";bool first=true;
    for(uint32_t i=0;i<EOS_LobbySearch_GetSearchResultCount(search,&count);i++){
      EOS_LobbySearch_CopySearchResultByIndexOptions copy{};copy.ApiVersion=EOS_LOBBYSEARCH_COPYSEARCHRESULTBYINDEX_API_LATEST;copy.LobbyIndex=i;
      EOS_HLobbyDetails details=nullptr;
      if(EOS_LobbySearch_CopySearchResultByIndex(search,&copy,&details)!=EOS_Success)continue;
      EOS_LobbyDetails_CopyInfoOptions infoOpt{};infoOpt.ApiVersion=EOS_LOBBYDETAILS_COPYINFO_API_LATEST;
      EOS_LobbyDetails_Info* info=nullptr;
      if(EOS_LobbyDetails_CopyInfo(details,&infoOpt,&info)!=EOS_Success){EOS_LobbyDetails_Release(details);continue;}
      if(info->AvailableSlots>0 && info->LobbyOwnerUserId!=user){
        std::string lobbyId=info->LobbyId;std::string owner=id(info->LobbyOwnerUserId);
        std::string codeValue=getAttribute(details,"PUZ_CODE");
        if(!owner.empty()&&codeValue.size()==6){
          offers[lobbyId]={details,owner};details=nullptr;
          if(!first)json+=",";
          json+="{\"id\":"+quote(lobbyId)+",\"code\":"+quote(codeValue)+",\"name\":"+quote(getAttribute(offers[lobbyId].details,"PUZ_NAME"))+",\"game\":"+quote(getAttribute(offers[lobbyId].details,"PUZ_GAME"))+"}";
          first=false;
        }
      }
      EOS_LobbyDetails_Info_Release(info);if(details)EOS_LobbyDetails_Release(details);
    }
    ok("search",",\"rooms\":"+json+"]");
  });
}
static void impl_join(const char* offer) {
  auto it=offers.find(offer);
  if(it==offers.end()){fail("join",EOS_NotFound);return;}
  joiningHost=it->second.owner;owning=false;
  if(room==offer){ok("join",",\"peer\":"+quote(joiningHost));return;}
  EOS_Lobby_JoinLobbyOptions opt{};opt.ApiVersion=EOS_LOBBY_JOINLOBBY_API_LATEST;opt.LobbyDetailsHandle=it->second.details;opt.LocalUserId=user;
  EOS_Lobby_JoinLobby(lobby,&opt,nullptr,[](const EOS_Lobby_JoinLobbyCallbackInfo* d){
    if(d->ResultCode!=EOS_Success){fail("join",d->ResultCode);return;}
    room=d->LobbyId;ok("join",",\"peer\":"+quote(joiningHost));
  });
}
static int impl_send(const char* peer,const char* payload) {
  if(!user || room.empty())return -1;
  auto remote=EOS_ProductUserId_FromString(peer);
  const auto len=std::strlen(payload);if(len>1000)return -1;
  EOS_P2P_SendPacketOptions opt{};opt.ApiVersion=EOS_P2P_SENDPACKET_API_LATEST;opt.LocalUserId=user;opt.RemoteUserId=remote;opt.SocketId=&socketId;opt.Channel=1;
  opt.DataLengthBytes=(uint32_t)len;opt.Data=payload;opt.bAllowDelayedDelivery=EOS_TRUE;opt.Reliability=EOS_PR_ReliableOrdered;
  return (int)EOS_P2P_SendPacket(p2p,&opt);
}
static void impl_kick(const char* peer) {
  if(!user)return;
  EOS_P2P_CloseConnectionOptions close{};close.ApiVersion=EOS_P2P_CLOSECONNECTION_API_LATEST;close.LocalUserId=user;close.RemoteUserId=EOS_ProductUserId_FromString(peer);close.SocketId=&socketId;
  EOS_P2P_CloseConnection(p2p,&close);
  if(owning&&!room.empty()&&member(close.RemoteUserId)) {
    EOS_Lobby_KickMemberOptions opt{};opt.ApiVersion=EOS_LOBBY_KICKMEMBER_API_LATEST;opt.LocalUserId=user;opt.LobbyId=room.c_str();opt.TargetUserId=close.RemoteUserId;
    EOS_Lobby_KickMember(lobby,&opt,nullptr,[](const EOS_Lobby_KickMemberCallbackInfo*){});
  }
}
static void impl_leave(){destroy();}
static void impl_tick(){
  if(!platform)return;
  EOS_Platform_Tick(platform);
  if(!user)return;
  for(int i=0;i<64;i++){
    char buff[1170];uint32_t size=0;EOS_ProductUserId remote=nullptr;EOS_P2P_SocketId sid{};uint8_t channel=0, requested=1;
    EOS_P2P_ReceivePacketOptions opt{};opt.ApiVersion=EOS_P2P_RECEIVEPACKET_API_LATEST;opt.LocalUserId=user;opt.MaxDataSizeBytes=sizeof(buff);opt.RequestedChannel=&requested;
    if(EOS_P2P_ReceivePacket(p2p,&opt,&remote,&sid,&channel,buff,&size)!=EOS_Success)break;
    if(std::strcmp(sid.SocketName,socketId.SocketName)==0 && size<=1000 && member(remote))
      push("{\"type\":\"packet\",\"peer\":"+quote(id(remote))+",\"data\":"+quote(std::string(buff,size))+"}");
  }
}
static const char* impl_event(){
  if(events.empty())return nullptr;
  lastEvent=std::move(events.front());events.pop_front();return lastEvent.c_str();
}
static void impl_close(){
  if(platform){
    clearSearch();
    if(incoming!=EOS_INVALID_NOTIFICATIONID)EOS_P2P_RemoveNotifyPeerConnectionRequest(p2p,incoming);
    if(expiration!=EOS_INVALID_NOTIFICATIONID)EOS_Connect_RemoveNotifyAuthExpiration(connectHandle,expiration);
    EOS_Platform_Release(platform);
  }
  platform=nullptr;connectHandle=nullptr;lobby=nullptr;p2p=nullptr;user=nullptr;
  incoming=EOS_INVALID_NOTIFICATIONID;expiration=EOS_INVALID_NOTIFICATIONID;
  room.clear();leaving=false;owning=false;events.clear();lastEvent.clear();
  // Keep the process-global EOS initialization alive for subsequent rooms.
}


// EOS requires every C API call (including Tick) on the same native thread.
// A Dart isolate is not assumed to stay on a particular OS thread.
namespace {
class SdkThread {
  std::mutex mutex;
  std::condition_variable cv;
  std::deque<std::function<void()>> jobs;
  bool stopping=false;
  std::thread thread;
 public:
  SdkThread():thread([this] {
    for(;;) {
      std::function<void()> job;
      {
        std::unique_lock<std::mutex> lock(mutex);
        cv.wait(lock,[this]{return stopping||!jobs.empty();});
        if(stopping&&jobs.empty())return;
        job=std::move(jobs.front());jobs.pop_front();
      }
      job();
    }
  }) {}
  ~SdkThread(){
    {std::lock_guard<std::mutex> lock(mutex);stopping=true;}
    cv.notify_one();
    if(thread.joinable())thread.join();
  }
  template<class F> auto run(F f)->decltype(f()){
    auto task=std::make_shared<std::packaged_task<decltype(f())()>>(std::move(f));
    auto completion=task->get_future();
    {std::lock_guard<std::mutex> lock(mutex);jobs.emplace_back([task]{(*task)();});}
    cv.notify_one();return completion.get();
  }
};
SdkThread& sdkThread(){static SdkThread value;return value;}
}
API int puz_eos_open(const char* a,const char* b,const char* c,const char* d,const char* e,const char* f){return sdkThread().run([=]{return impl_open(a,b,c,d,e,f);});}
API void puz_eos_host(const char* a,const char* b,const char* c,int d,int e){sdkThread().run([=]{impl_host(a,b,c,d,e);});}
API void puz_eos_search(const char* a){sdkThread().run([=]{impl_search(a);});}
API void puz_eos_join(const char* a){sdkThread().run([=]{impl_join(a);});}
API int puz_eos_send(const char* a,const char* b){return sdkThread().run([=]{return impl_send(a,b);});}
API void puz_eos_kick(const char* a){sdkThread().run([=]{impl_kick(a);});}
API void puz_eos_leave(){sdkThread().run([]{impl_leave();});}
API void puz_eos_tick(){sdkThread().run([]{impl_tick();});}
API const char* puz_eos_event(){return sdkThread().run([]{return impl_event();});}
API void puz_eos_close(){sdkThread().run([]{impl_close();});}
API void puz_eos_foreground(int active){
  sdkThread().run([=]{if(platform)EOS_Platform_SetApplicationStatus(platform,active?EOS_AS_Foreground:EOS_AS_BackgroundSuspended);});
}
