// 协议常量（固定值，与服务端严格对齐）
const String kBaseUrl = 'https://weapp.szajly.com';
const String kPathContractList = '/api/wechat/get/aj/contract/list';
const String kPathDetail = '/api/wechat/smart/lock/detail';
const String kPathOpen = '/api/wechat/smart/lock/open';
const String kPathRecord = '/api/wechat/smart/lock/open/record/result';
const String kPathDoorList = '/api/wechat/smart/door/control';
const String kPathGateList = '/api/wechat/smart/door/control';
const String kPathGateRemoteOpen = '/api/wechat/smart/door/control/remote/open';
const String kPathGateOpenRecord = '/api/wechat/smart/door/control/open/record';
const String kPathMeterList = '/api/wechat/smart/device/detail';
const String kPathWaterInfo = '/api/wechat/water/getInfo';
const String kPathElectricRecord = '/api/wechat/smart/electricity/usage';
const String kPathWaterRecord = '/api/wechat/water/getMoreUseHistory';

// 可选构建注入的小程序标识（--dart-define=WX_MINI_APP_ID=...）；未注入时自动从粘贴的请求头提取
const String kDefaultWxMiniAppId = String.fromEnvironment('WX_MINI_APP_ID');
const String kModel = 'microsoft';
const String kSystem = 'Windows 11 x64';
const String kAppVersion = '4.1.15.13';

const String kRoomServiceUuid = '00000001-0000-1000-8000-00805f9b34fb';
const String kDoorServiceUuid = '0886b765-9f76-6472-96ef-ab19c539878a';
const String kWriteCharUuid = '00000002-0000-1000-8000-00805f9b34fb';
const String kNotifyCharUuid = '00000003-0000-1000-8000-00805f9b34fb';

const String kRoomOk = 'EE08';
const String kDoorOk = 'AC01C8';

const String kUserAgent =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/144.0.0.0 Safari/537.36 '
    'MicroMessenger/7.0.20.1781(0x6700143B) NetType/WIFI '
    'MiniProgramEnv/Windows WindowsWechat/WMPF';
