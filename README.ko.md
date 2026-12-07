[中文](README.md) · [English](README.en.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Português](README.pt-BR.md)

# AirPlay 자동 수락

Windows의 TuneBlade 같은 서드파티 AirPlay 송신기에서 이 Mac으로 오디오를 보낼 때마다 macOS가 "… would like to AirPlay to this Mac" 확인 창을 띄우고, 매번 **Accept**를 눌러야 합니다. 이 도구가 대신 눌러 줍니다.

- 창이 뜨는 즉시 클릭 (보통 0.1초 이내)
- 로그인 시 자동 실행, 설치 후에는 신경 쓸 필요 없음
- Intel / Apple Silicon 모두 지원 (macOS 13 이상)

## 사용 상황

- **주 용도: Windows → Mac 오디오 전송.** Windows의 TuneBlade(또는 비슷한 송신 앱)에서 이 Mac으로 연결할 때마다 확인 창이 뜨는데, 그 클릭을 자동화합니다.
- **Apple 기기(iPhone / iPad / Mac):** 보통 필요 없습니다. 대부분 그냥 연결되며, 확인 창이 뜨면 이 도구가 똑같이 처리합니다.
- Accept / Decline 형태의 AirPlay 확인 창이라면 어떤 송신기든 동작합니다.

## 설치 (3단계)

### 1. 다운로드

[Releases](https://github.com/JesseBa1/airplay-accept/releases/latest)에서 `airplay-accept-v1.0.1.zip`을 받아 **고정된 폴더**(예: `서류/AirPlayAutoAccept`)에 압축을 풉니다.

> 압축을 푼 뒤 폴더를 옮기지 마세요. 옮기면 권한을 다시 부여해야 합니다.

### 2. 설치 스크립트 실행

압축을 푼 폴더에서 `install.command`(설치)를 **우클릭** → 열기 → 다시 열기.

터미널이 열리고 로그인 자동 실행을 등록한 뒤 「손쉬운 사용」 설정을 엽니다. **3/3 完成**(완료)이 보이면 창을 닫아도 됩니다.

### 3. 권한 허용

「시스템 설정 > 개인정보 보호 및 보안 > 손쉬운 사용」에서:

1. 왼쪽 아래 **＋** 클릭
2. 압축을 푼 폴더의 `airplay-accept` 선택 (터미널에도 전체 경로가 표시됩니다)
3. **airplay-accept** 스위치를 켜기

이제 다음 AirPlay 요청부터 자동으로 수락됩니다.

## 확인 방법

한 번 연결해 보고 로그를 확인합니다:

```sh
tail -f ~/Library/Logs/airplay-accept.log
```

아래 줄이 보이면 동작 중입니다(로그 본문은 중국어입니다):

```
[airplay-accept] 就绪（自动接受），监听 AirPlayUIAgent / ControlCenter / NotificationCenter
```

자동 클릭 때마다 `按钮="Accept" … -> 已点击`(클릭함) 줄도 기록됩니다.

## 제거

`uninstall.command`(제거)를 **우클릭** → 열기.

또는 직접:

```sh
launchctl bootout "gui/$(id -u)/com.local.airplay-accept"
rm ~/Library/LaunchAgents/com.local.airplay-accept.plist
```

마지막으로 「손쉬운 사용」에서 **airplay-accept**를 삭제하세요.

## 자주 묻는 질문

**"확인되지 않은 개발자의 앱이기 때문에 열 수 없습니다"**

우클릭 → 열기 → 다시 열기. 그래도 안 되면 터미널에서(경로는 본인 환경에 맞게):

```sh
xattr -dr com.apple.quarantine ~/Documents/AirPlayAutoAccept
```

**계속 확인 창이 뜨고 로그에 아무것도 없음**

「손쉬운 사용」에서 `airplay-accept` 스위치가 켜져 있는지 확인한 뒤:

```sh
launchctl kickstart -k "gui/$(id -u)/com.local.airplay-accept"
```

그래도 안 되면 `~/Library/Logs/airplay-accept.log` 마지막 몇 줄과 함께 Issue를 남겨 주세요.

**송신 측에서 4자리 비밀번호를 요구함**

「시스템 설정 > 일반 > AirDrop 및 Handoff > AirPlay 수신기」에서 「암호 요구」를 끄세요. 코드는 직접 입력해야 하며 자동화할 수 없습니다.

**로그 위치**

`~/Library/Logs/airplay-accept.log`

**새 Mac / 폴더를 옮김**

`install.command`를 다시 실행하고 「손쉬운 사용」에서 `airplay-accept`를 다시 켜세요(권한은 파일 경로에 연결됩니다).

## 소스에서 빌드

```sh
./build.sh          # 현재 폴더에 universal 바이너리(x86_64 + arm64) 생성
OUT=dist/airplay-accept ./build.sh   # 출력 경로 지정
```

Xcode Command Line Tools가 필요합니다(`xcode-select --install`).

## 동작 방식

- macOS 기본 「손쉬운 사용」 API로 시스템 확인 창을 감시하고 **Accept**를 누릅니다. 프로세스 주입이나 시스템 파일 수정은 하지 않습니다.
- 이 Mac에서는 확인 창이 `NotificationCenter`의 `AXSystemDialog`로 표시되고, 버튼 이름은 `description`에 들어 있습니다(제목은 비어 있음). 도구는 이 형식도 처리합니다.
- `AirPlayUIAgent` / `ControlCenter` / `NotificationCenter`를 감시하며 창이 뜨는 즉시 클릭하고, 0.5초 폴링으로 보완합니다.
- 송신 기기 이름이나 시스템 언어에 의존하지 않습니다. 현지화된 Accept / Allow 버튼을 우선 매칭하고, 없으면 「Decline과 짝을 이루는 버튼이 있고 시스템 대화상자인지」로 판단합니다.
- 이 Mac의 확인 창만 처리하며, 서드파티 수신 앱에는 적용되지 않습니다.

## 보안

자동 수락은 **같은 네트워크에서 허용된 기기가 확인 없이 AirPlay할 수 있음**을 뜻합니다. 「AirPlay 허용」을 「현재 사용자 / 연락처」로 유지하거나, 필요할 때만 이 도구를 실행하세요.

## 기여자

- [JesseBa1](https://github.com/JesseBa1) — 요구사항, 테스트, 릴리스
- DeepSeek — 코드 협업

## 유지 관리

- 손쉬운 사용 권한은 **절대 경로**에 연결됩니다. 폴더를 옮기거나 다시 빌드하면 재허용이 필요합니다.
- 로그 실시간 출력은 LaunchAgent의 `NSUnbufferedIO=YES`에 의존합니다.
