# dji-vibe-mic

<img align="right" width="10%" src="Docs/Icon.png" alt="은색 DJI 명판과 파란색 표시등이 달린 검은색 송신기">

[English](README.md) · [简体中文](README.zh-Hans.md) · [繁體中文](README.zh-Hant.md) · [日本語](README.ja.md) · **한국어**

**버튼 하나. 세 가지 동작. 어떤 앱에서나.**

DJI Mic의 연결 버튼으로 어느 앱에서나 여러 번 나누어 받아쓰고, 전송하거나 실행을 취소하세요. 마이크가 소리를 담고 받아쓰기 앱이 음성 인식(ASR)을, 현재 앱이 편집을 담당합니다. Codex에서 음성으로 코딩하거나 전역 단축키를 지원하는 다른 받아쓰기 앱으로 글을 쓸 수 있습니다.

**독립 오픈 소스 프로젝트입니다.** DJI, OpenAI, Apple과 제휴 관계가 없으며 세 회사의 공식 제품이나 인증 제품이 아닙니다.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/ko/Selector-dark.gif">
    <img src="Docs/Screenshots/ko/Selector.gif" width="470" alt="한 번 눌러 깨운 뒤 실행 취소가 켜지면 다시 눌러 확정합니다. 누르지 않으면 취소됩니다.">
  </picture>
</p>

[설치](#install) · [기기 연결](#setup) · [Codex 설정](#codex) · [업데이트 및 제거](#update)

**조작법** · 한 번 눌러 메뉴를 열고 원하는 아이콘이 켜지면 다시 눌러 확정하세요. 기다리면 취소됩니다. **Codex가 dji-vibe-mic으로 받아쓰는 중에는 한 번만 누르면 메뉴를 열지 않고 종료됩니다.**

| 기본 순서 | 단축키 | 동작 |
| --- | --- | --- |
| 첫 박자 | ⌃⌥D | 받아쓰기 시작. 받아쓰기 중에는 한 번 눌러 종료 |
| 둘째 박자 | Return ↩ | 현재 앱에 따라 전송, 줄바꿈 또는 확인 |
| 셋째 박자 | ⌘Z | 편집기에서 마지막 동작 실행 취소 |

기본 순서는 **받아쓰기 → 전송 → 실행 취소**입니다. ‘단축키 → 동작 순서’에서 원하는 순서로 바꿀 수 있습니다. 업데이트하면 기존 순서가 유지됩니다. 순서를 바꿔도 각 동작의 단축키는 그대로입니다.

**단축키 → 받아쓰기만 사용**은 기본적으로 꺼져 있습니다. 켜면 한 번 눌러 시작하고 다시 눌러 종료합니다. 메뉴와 전송, 실행 취소는 숨겨지고 박자 보정은 필요 없습니다. 어느 모드에서도 빠르게 두 번 누르지 마세요.

**빠르게 연속해서 누르는 방식을 없앤 이유**　1세대 DJI Mic Mini 펌웨어는 페어링 버튼을 빠르게 두 번 누르면 수신기 모드로 전환할 수 있습니다. [DJI 안내](https://repair.dji.com/help/content?customId=01700007737&spaceId=17&re=CN&lang=zh-CN&documentType=&paperDocType=ARTICLE)는 파란색 LED가 깜박일 때를 설명합니다. Mac과 연결되어 파란색 LED가 켜진 상태에서도 녹색으로 깜박이며 연결이 끊긴 사례가 있습니다. Mac에서는 이 동작을 막을 수 없습니다. 한 번 누르고 원하는 아이콘이 켜지면 다시 누르세요. 녹색으로 깜박이면 누르기를 멈추고 [다시 연결하세요](#setup).

**보정이 필요한 이유**　‘받아쓰기’가 켜졌을 때 눌러도 Mac에 Bluetooth 신호가 도착할 때는 이미 다음 박자로 넘어갈 수 있습니다. 송신기마다 지연 시간이 다르고 사람마다 버튼을 누르는 시점도 다릅니다. 보정은 실제 선택에서 시간 차이를 추정해 연습과 실제 사용에 똑같이 적용합니다. 펌웨어 동작은 바뀌지 않습니다.

[Mac 검증 결과](Docs/Verification.md) · [실기기 점검표](Docs/Hardware.md)

### 2.0 · 내 DJI Mic 테스트하기

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/en/Models-dark.png"><img src="Docs/Screenshots/en/Models.png" width="610" alt="DJI Mic Mini · Mini 2 · Mini 2S · Mic · Mic 2 · Mic 3"></picture>
</p>

‘연습’에서는 식별된 기기를 자동으로 표시합니다. 화살표나 모델 이름을 눌러 6종의 3D 미리 보기를 바꿔도 연결은 유지됩니다. 여러 송신기와 호환되는 수신기는 송신기 모델을 구분하지 못할 수 있습니다. 모델 옆 호환성 링크에서 진행 상황을 확인하고 결과를 공유하세요.

**1세대 DJI Mic Mini**를 기준으로 실기기 테스트를 진행했습니다. 아래 Bluetooth 페어링 방법은 1세대용입니다. 다른 모델은 해당 설명서를 따르세요.

**DJI Mic Mini 2 · Bluetooth 실험 지원**　송신기를 한 대만 연결하고 ‘연습’에서 보정한 후 빈 문서에서 시험하세요. 모델 이름 식별 방법을 제시한 [John15263](https://github.com/John15263/dji-vibe-mic/commit/eefa84fb1ba849228d4b52cfe9f49ecfa65455fb) 님과 Mini 2 한 대에서 버튼 신호와 오디오 디코딩을 확인한 [bruiselea](https://github.com/bruiselea/dji-vibe-mic-mini2/blob/a76c1f260e905130b96c496f134266059bac19c8/Docs/Mini2.ja.md) 님께 감사드립니다. Mini 2의 전체 받아쓰기 과정, 전송, 실행 취소, 수신기 연결은 아직 실기기 검증이 필요합니다.

**DJI Mic Mini 2S, DJI Mic 2, DJI Mic 3, 1세대 DJI Mic**도 실기기로 시험할 수 있습니다. 호환되는 Bluetooth 직렬 포트나 수신기 버튼 인터페이스가 감지되면 1세대 Mini 프로토콜을 시도합니다. 1세대 Mic은 수신기부터 시험하세요. 이 네 모델은 실기기 검증이 필요합니다. 오디오와 버튼은 따로 확인하세요.

전체 Xcode를 사용할 때 발생하는 Homebrew 빌드 문제를 찾아주신 [qzz0518](https://github.com/Misakago/dji-vibe-mic/pull/4) 님께도 감사드립니다.

### 커뮤니티 개발 계획 · WIP

- [DJI 마이크 지원 확대](https://github.com/Misakago/dji-vibe-mic/issues/5) · 송신기 한 대만 연결하고 ‘연습’에서 테스트하세요. 모델, 펌웨어, 연결 방식, 버튼과 오디오 및 재연결 결과를 이슈나 PR로 알려 주세요. 녹음 파일이나 기기 식별 정보는 올리지 마세요.
- **Windows 11** · 현재 이 프로젝트는 macOS 버전만 배포합니다. 1세대 Mic Mini의 [USB 수신기 연결](https://github.com/Misakago/dji-vibe-mic/issues/6) 또는 [Bluetooth 직접 연결](https://github.com/Misakago/dji-vibe-mic/issues/7)을 테스트해 주세요. Windows 수신기 지원은 [HYAIPE](https://github.com/HYAIPE/dji-viber-mic/tree/4e1697301d8779942a7da21e3fe2fc1d74ae74ac)와 [AugmentedCamel](https://github.com/AugmentedCamel/dji-vibe-mic/tree/4530602bc5ab2fd95d5ce81c6d7599c9c981176a/Windows)의 오픈 소스 포크에서 살펴볼 수 있습니다. [@2217173240](https://github.com/2217173240) 님과 커뮤니티 여러분을 Windows 버전 개발에 초대합니다.

수신기 연구에 도움을 주신 분들 [taka-stack](https://github.com/Misakago/dji-vibe-mic/pull/1) · [JosssphZhou](https://github.com/JosssphZhou/dji-vibe-mic/tree/19999a68efb7a3e627e7ffb2cd94dfa71f75ffc3) · [Mic Control](https://miccontrol.app/blog/dji-receivers-same-usb-id/)

<a id="install"></a>
## Homebrew로 설치

Apple Silicon을 탑재한 Mac, macOS 26 이상, 표준 경로에 설치된 [Homebrew](https://brew.sh/)가 필요합니다.

```sh
brew install --cask misakago/tap/dji-vibe-mic
```

Homebrew에서 Cask를 신뢰할지 물으면 이름이 `misakago/tap/dji-vibe-mic`인지 확인한 뒤 승인하세요.

**새 Mac에서는 Apple [명령줄 도구](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools/)만으로 빌드할 수 있습니다.** Xcode 전체를 설치할 필요는 없습니다. 도구가 없다면 `xcode-select --install`을 실행하고 설치가 끝난 후 위 명령을 실행하세요. 버전이 오래된 경우 ‘시스템 설정 → 일반 → 소프트웨어 업데이트’에서 업데이트하세요. Swift 6.2 이상과 macOS 26 이상의 SDK가 필요합니다.

[Tap](https://github.com/Misakago/homebrew-tap)이 해당 태그의 소스 아카이브를 SHA256으로 확인한 다음 일반 사용자 권한으로 두 구성 요소를 로컬에서 빌드하고 서명합니다.

- `/Applications/dji-vibe-mic.app`
- `/Library/Audio/Plug-Ins/HAL/DictationInput.driver` — 전용 가상 입력 장치인 **dji-vibe-mic**을 추가합니다.

Homebrew로 처음 설치하면 ‘기기’ 화면이 자동으로 열립니다. 이후에는 Finder나 Spotlight에서 앱을 다시 열 수 있습니다.

오디오 플러그인을 기록할 때 macOS에서 관리자 승인을 요청합니다. 앱은 Mac에서 서명되며 **Apple 공증을 받지 않았습니다**. Gatekeeper는 켜 둔 채 일반 사용자로 Homebrew를 실행하세요. 설치 프로그램은 오디오 서비스를 재시작하지 않습니다. ‘로드 대기 중’이 표시되면 [복구 방법](#repair)을 참고하세요.

기존 로컬 설치본에서 이전할 때도 받아쓰기를 끝내고 같은 명령을 사용합니다. `~/Applications`에 있는 같은 이름의 앱을 확인해 이전하며 설정은 유지됩니다. 직접 복사한 앱이 있다면 응용 프로그램 폴더의 한 개만 남기세요. 1.0.3부터 로그인 키체인에 전용 서명 ID를 보관합니다. 이전 서명에서 처음 전환할 때 macOS가 Bluetooth와 손쉬운 사용 권한을 다시 요청할 수 있습니다. 이후 업데이트는 같은 ID를 사용합니다.

<a id="setup"></a>
## 처음 설정하기

‘기기 → 언어’에서 한국어, 중국어 간체, 중국어 번체, 영어, 일본어 또는 시스템 설정을 선택할 수 있습니다. 받아쓰기 앱에서 **dji-vibe-mic (Virtual)**을 선택하세요. 드라이버 2.1.2에서 이름만 바뀌고 UID는 유지됩니다. 이전 이름이 표시되면 편할 때 Mac을 재시동하고 앱을 다시 여세요.

**단축키 전송에 필요한 권한**　‘기기 → 손쉬운 사용 → 설정 열기…’를 누르고 dji-vibe-mic을 켜세요. 목록에 없으면 ‘+’를 눌러 응용 프로그램 폴더에서 추가하세요. 상태는 자동으로 갱신됩니다. 연습과 설정 안내는 단축키를 보내지 않습니다. 받아쓰기만 쓰려면 연결 전에 ‘단축키 → 받아쓰기만 사용’을 켜고 2~3단계를 건너뛰세요.

**수신기를 사용하시나요?** 송신기와 DJI 수신기를 페어링한 뒤 **수신기**를 USB 케이블로 Mac에 연결하세요. ‘기기 → 연결 방식’에서 ‘수신기 우선’을 선택하면 수신기를 사용할 수 없을 때 Bluetooth로 전환합니다. ‘수신기만’을 선택하면 전환하지 않습니다. 버튼에는 입력 모니터링 권한이, 수신기 오디오에는 마이크 권한이 필요합니다. 수신기만 사용한다면 Bluetooth 페어링과 보정을 건너뛰세요. 시험 지원 수신기는 연결할 때마다 ‘연습’에서 송신기의 **실제 연결 버튼**을 한 번 짧게 누르면 단축키가 활성화됩니다. 화면의 모델을 클릭하면 버튼 입력만 모의 실행됩니다.

1. ‘기기’에서 ‘버튼 감지 시작’이 보이면 클릭하세요. 수신기는 케이스 안에 두고 송신기 한 대만 꺼내 LED를 켜 둡니다. 페어링 버튼을 약 2초간 누르고 macOS Bluetooth 설정에서 DJI Mic Mini를 연결한 다음 앱의 Bluetooth 접근을 허용하세요.
2. **Bluetooth 메뉴를 처음 사용할 때는 반드시 보정하세요.** 앱으로 돌아오면 ‘연습 → 보정…’이 자동으로 열립니다. 앱이 백그라운드에 있으면 페어링 버튼을 한 번 눌러 안내를 여세요. 안내에 따라 여섯 번 선택하세요. 매번 버튼을 눌렀다 완전히 놓고 목표 아이콘이 켜진 시간의 중간쯤에 다시 누르세요. 마지막에는 한 번만 누르고 막대가 사라질 때까지 기다리세요. ‘이 타이밍 사용’을 눌러 저장하기 전에는 Bluetooth 단축키가 비활성화됩니다.
3. ‘연습’에서 송신기로 세 동작을 확인하세요. 3D 마이크를 클릭해 연습할 수도 있습니다. 받아쓰기를 선택한 뒤 한 번 눌러 모의 받아쓰기를 종료하고 전송과 실행 취소를 연습하세요. 연습 중에는 단축키를 보내지 않습니다. 첫 박자는 550 ms 후에 시작하며 박자 사이에 누르면 취소됩니다. 막대는 시스템 화면 모드를 따릅니다. ‘단축키’에서 박자 길이와 강조 색상을 바꿀 수 있습니다. 송신기와 박자 길이 조합마다 따로 보정하여 Mac에 저장합니다. 수신기는 보정이 필요 없습니다.
4. ‘연습’을 마치고 ‘기기’의 ‘가상 마이크’ 옆에 **dji-vibe-mic**이 표시되는지 확인한 다음 입력란에 커서를 두세요. 표시되지 않으면 [복구 방법](#repair)을 참고하세요.

**사운드 출력 보호는 기본으로 켜져 있습니다.** 짧은 알림음도 DJI로 재생되면 버튼 신호가 끊길 수 있습니다. 연결 시 macOS가 출력을 DJI로 바꾸면 앱이 일반 사운드와 효과음의 이전 출력 장치를 각각 복원합니다. 앱을 열 때 이미 DJI가 선택되어 있거나 헤드폰 연결이 끊겼다면 ‘기기 → 사운드 설정…’에서 안전한 출력 장치를 선택하세요. 앱이 임의로 스피커를 대신 선택하지 않습니다. 다른 오디오 관리 도구를 사용한다면 ‘기기 → 진단…’에서 ‘사운드 출력 보호’를 끌 수 있습니다.

<details>
<summary>Bluetooth 보정 화면 보기(모의 버튼 입력)</summary>

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/ko/Calibration-dark.png"><img src="Docs/Screenshots/ko/Calibration.png" width="420" alt="Bluetooth 보정 화면 보기(모의 버튼 입력)"></picture>
</p>

</details>

<a id="codex"></a>
### Codex 설정

**소리와 버튼이 전달되는 과정**　Codex에서는 데스크톱 앱의 전역 받아쓰기를 사용합니다. 사용자나 에이전트는 마이크와 단축키를 맞추면 됩니다. API 키, 확장 프로그램, `config.toml` 변경은 필요 없습니다.

| 단계 | 동작 원리 | 확인 사항 |
| --- | --- | --- |
| 수음 | DJI Mic → dji-vibe-mic → 전용 가상 입력 | ChatGPT의 음성 설정에서만 ‘dji-vibe-mic (Virtual)’을 선택하세요. macOS의 기본 입력은 그대로 두세요. |
| 받아쓰기 | 받아쓰기를 시작하거나 멈출 때 ⌃⌥D를 한 번 보냅니다. | 두 앱의 단축키를 맞추세요. |
| 편집 | 데스크톱 앱이 커서 위치에 텍스트를 삽입합니다. 실행 취소는 ⌘Z, 전송은 Return입니다. | 먼저 Codex 입력란에 커서를 두세요. 실행 취소 범위와 Return의 전송 또는 줄바꿈 동작은 편집기에 따라 달라집니다. |

**기기 → Codex 설정 ↗**을 클릭하면 [Codex가 포함된 새 ChatGPT 데스크톱 앱](https://help.openai.com/ko-kr/articles/20001276-moving-to-the-new-chatgpt-desktop-app)의 설정 홈이 열리고 이동할 수 있는 작은 안내 창이 나타납니다. 사이드바에서 **음성 스타일**을 선택한 후 아래 두 항목을 설정하세요. ‘스크린샷 보기’를 누르면 오프라인에서도 중국어 단축키 설정 화면를 확인할 수 있습니다.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/ko/Guide-dark.png"><img src="Docs/Screenshots/ko/Guide.png" width="380" alt="가상 마이크와 한 번 누르기 단축키를 보여 주는 설정 안내"></picture>
</p>

1. ‘일반 → 마이크’에서 **dji-vibe-mic (Virtual)** 항목을 선택하세요. 이 설정은 ChatGPT의 받아쓰기와 음성 채팅에 모두 적용됩니다. macOS의 기본 입력은 그대로 두세요.
2. **받아쓰기 → 모든 앱에서 받아쓰기** 아래의 ‘한 번 누르기 단축키’에 **⌃⌥D**(Control + Option + D)를 지정하세요. 한 번 누르면 시작하고 다시 누르면 멈춥니다. ‘ChatGPT에서 받아쓰기’와 길게 누르는 단축키는 그대로 두세요.

dji-vibe-mic의 ‘단축키 → 받아쓰기’에도 같은 키를 지정하세요. Esc를 누르면 단축키 입력이 취소됩니다. 다른 키를 쓰려면 양쪽을 함께 바꾸고, 여러 받아쓰기 앱에 같은 키를 중복 등록하지 마세요.

**사용자와 에이전트를 위한 점검 순서**　먼저 ‘받아쓰기 테스트’를 누른 뒤 필요하면 아래 키보드 테스트와 비교하세요. 막대가 나타나지 않으면 단축키 설정과 충돌을, 소리가 없으면 마이크 선택과 권한, 가상 입력 상태를 확인하세요. 실제 버튼만 작동하지 않으면 보정을 마쳤는지, 연습을 종료했는지, 손쉬운 사용을 허용했는지 확인하세요. 실수로 전송하지 않도록 빈 문서에서 테스트하세요.

‘기기 → 진단…’에서 버튼 연결, 보정, 최근 확인, 키 전송 권한, 드라이버, 레벨과 오류 횟수를 확인하세요. 레벨은 오디오 전송 중에만 표시됩니다. Bluetooth로 직접 연결하면 ‘기기 → Bluetooth’에 macOS가 보고한 송신기 배터리 잔량이 표시됩니다. 기기 화면이 보일 때만 약 1분마다 갱신됩니다. USB 연결, 잔량 정보 누락 또는 송신기를 구별할 수 없는 경우에는 표시하지 않습니다. Codex ‘실행 중’은 앱이 열려 있다는 뜻입니다. 앱 또는 내장 도우미 프로세스의 입력이 확인된 경우에만 ‘가상 마이크 사용 중’으로 표시합니다.

**기기 → 모든 앱에서 받아쓰기 → 받아쓰기 테스트**를 선택하면 실제 전역 받아쓰기가 시작됩니다. 설정 창을 활성 상태로 두고 마이크를 살짝 두드리세요. Codex 받아쓰기 막대, Core Audio에서 확인한 Codex의 ‘dji-vibe-mic’ 사용 여부, 가상 입력으로 전달된 오디오 신호를 차례로 확인합니다. 음성은 받아쓰기 앱에서 처리하며 변환된 텍스트는 검사하지 않습니다.

이미 녹음 중이면 키를 보내지 않습니다. 권한이 있으면 ⌃⌥D 등 Control–Option과 영문자 조합을 자동으로 보냅니다. 그 외에는 화면 안내를 따르세요. 설정 창을 앞에 두세요. 약 3초 후 또는 ‘테스트 종료’를 누르면 같은 녹음이 진행 중인지 확인한 뒤 단축키를 한 번만 보내고 막대가 사라지고 Codex가 입력을 해제할 때까지 기다립니다. 종료가 확인되지 않으면 받아쓰기가 계속되는 경우에만 단축키를 누르세요.

전송이 차단되면 ‘기기 → 진단…’에서 최근 결과를 보고 ‘시스템 설정 → 개인정보 보호 및 보안 → 손쉬운 사용’을 확인하세요. 확정할 때까지 입력란에 초점을 유지하세요. 차단된 동작은 다시 전송되지 않습니다.

<details>
<summary>단축키 스크린샷 보기(중국어 화면)</summary>

<img src="Docs/Screenshots/Codex/SingleTap.png" width="680" alt="‘모든 앱에서 받아쓰기’ 아래의 ‘한 번 누르기 단축키’를 ⌃⌥D로 설정한 화면">

</details>

### 받아쓰기 확인

텍스트 편집기에서 빈 문서를 열고 ⌃⌥D를 누른 뒤 짧게 말하고 ⌃⌥D를 다시 누르세요. 글자가 나타나면 Codex 입력란에 커서를 놓고 송신기의 페어링 버튼으로 같은 동작을 해 보세요.

‘받아쓰기’를 선택해 시작하세요. 말을 잠시 멈춘 상태에서도 **한 번 누르면 종료**됩니다. Codex의 받아쓰기 상태를 확인할 수 없으면 평소처럼 메뉴가 열립니다. 아직 받아쓰기 중이라면 ‘받아쓰기’를 선택해 종료하세요. 글자가 나타나면 다음 문단을 이어서 말하세요. 필요하면 실행 취소를 선택하고 내용을 확인한 뒤 전송을 선택하세요.

메뉴 막대 아이콘 오른쪽 아래에 마이크가 표시되면 DJI 오디오 입력이 준비된 상태입니다. 받아쓰기를 마쳐도 마이크 표시는 유지됩니다. 일시 정지 중이거나 오디오 입력을 사용할 수 없으면 사선이 표시됩니다. 앱이 가상 마이크를 사용할 때만 오디오를 처리합니다. 페어링 버튼의 연결 상태는 메뉴 하단에서 확인하세요.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/ko/Menu-dark.png"><img src="Docs/Screenshots/ko/Menu.png" width="236" alt="메뉴 막대의 단축키와 하단 제어 버튼"></picture>
</p>

<table><tr>
<td width="33%" valign="top"><picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/ko/Device-dark.png"><img src="Docs/Screenshots/ko/Device.png" width="320" alt="기기, 권한, 가상 마이크, 소프트웨어 업데이트"></picture></td>
<td width="33%" valign="top"><picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/ko/Shortcuts-dark.png"><img src="Docs/Screenshots/ko/Shortcuts.png" width="320" alt="단축키, 강조 색상 및 박자 길이"></picture></td>
<td width="33%" valign="top"><picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/ko/Practice-dark.png"><img src="Docs/Screenshots/ko/Practice.png" width="320" alt="3D 송신기로 연습"></picture></td>
</tr></table>

스크린샷은 GitHub의 밝은 모드와 어두운 모드에 맞춰 바뀝니다. 기기 화면의 송신기와 배터리 잔량은 예시입니다. 메뉴는 일시 정지 상태를, 연습 화면은 화면에서 버튼을 누른 결과를 보여 줍니다.

## 오디오 및 개인정보 보호

- 버튼 감시를 켜면 페어링 버튼을 확인하며 가상 마이크를 읽는 클라이언트가 있을 때만 오디오를 디코딩하거나 전달합니다. 마지막 클라이언트가 입력을 해제하면 처리를 멈춥니다. 일시 정지 중에는 무음입니다.
- 기본값은 ‘Bluetooth 우선’입니다. 두 우선 모드 모두 선호하는 연결을 사용할 수 없을 때 다른 연결을 시도하고 복구되면 돌아옵니다. ‘Bluetooth만’과 ‘수신기만’은 전환하지 않습니다. 전환할 때 진행 중인 버튼 동작은 취소됩니다. 사용할 수 있는 음원이 없으면 무음을 유지합니다. 앱은 기기 페어링을 변경하지 않습니다.
- 직접 연결에는 Bluetooth 권한이 필요합니다. 연습과 Codex 설정에는 손쉬운 사용 권한이 필요하지 않습니다. 안내 창은 ChatGPT 화면을 읽거나 조작하지 않습니다. 키 전송에는 손쉬운 사용 권한이 필요합니다. 받아쓴 텍스트는 Codex가 삽입합니다. 전송과 실행 취소는 기본적으로 키보드에서 Return과 ⌘Z를 누르는 것과 같습니다. 앞에 있는 창을 확인하며 입력란은 검사하지 않습니다. 앱에 따라 Return을 누르면 줄이 바뀌거나 버튼이 실행될 수 있습니다. 이 앱에서 입력 모니터링은 수신기 버튼에만, 마이크 권한은 수신기 오디오 전달에만 사용합니다. 받아쓰기 앱의 권한은 별도입니다.
- 출력 장치 선택은 메모리에만 보관합니다. 시스템 기본 입력을 변경하거나 내장 마이크로 전환하지 않습니다. 접근이 허용된 다른 앱도 가상 마이크를 읽을 수 있습니다. 마이크 사용 여부만으로는 받아쓰기 중인지 알 수 없습니다. 한 번 눌러 종료할 때는 버튼을 누를 때와 뗀 후에 같은 Codex 받아쓰기 막대가 표시되고 Codex가 가상 마이크를 사용하는지 확인합니다. 창 제목이나 화면 내용, 받아쓴 텍스트는 읽지 않습니다.
- 오디오를 저장하거나 업로드하지 않습니다. 입력란과 클립보드를 읽거나 시스템 키 입력을 기록하지 않습니다. 음성 인식은 선택한 클라이언트가 처리합니다. 네트워크는 업데이트 확인과 설치에만 사용합니다. ‘소프트웨어 업데이트’를 보조 클릭하면 익명 진단 요약을 복사할 수 있습니다. 자동으로 전송되는 정보는 없습니다.

패킷 손실, 창 전환, 다른 키보드나 마우스 조작, 기기 전환이 감지되면 판정 중인 동작을 취소합니다. USB HID 보고서로 여러 송신기를 구분하지 못할 수 있으므로 수신기 한 대에 송신기 한 대를 권장합니다. [프로토콜](Docs/Protocol.md)과 [인터페이스 검토](Docs/Interface.md)를 참고하세요.

<a id="update"></a>
## 업데이트 및 제거

‘기기 → 소프트웨어 업데이트’에서 버전 번호를 누르면 릴리스 노트가 열립니다. 24시간마다 정식 버전을 확인하고 실패하면 간격을 늘립니다. 1.0.4부터는 사용 중이 아닐 때 새 버전마다 한 번씩 변경 사항이 팝업으로 표시됩니다. ‘나중에’를 누르면 현재 버전을 계속 사용할 수 있습니다. 수동 확인 시 최신 버전이거나 오프라인이어도 결과가 표시됩니다. ‘업데이트’를 누르면 사용이 끝나기를 기다렸다가 Homebrew로 업데이트한 후 기존 설정으로 다시 열립니다. 정상인 동일 버전 드라이버는 유지하며 변경이 필요한 경우 미리 안내합니다. 로컬 설치본은 [Homebrew로 이전](#install)할 수 있습니다.

터미널에서도 업데이트할 수 있습니다.

```sh
brew upgrade --cask dji-vibe-mic
```

받아쓰기를 종료하고 클라이언트에서 다른 입력을 선택하세요. 다음 명령은 앱, 로그인 항목, 가상 마이크를 제거하고 개인 설정을 남깁니다.

```sh
brew uninstall --cask dji-vibe-mic
```

설정까지 지우려면 `brew uninstall --cask --zap dji-vibe-mic`을 사용합니다. 다음 재시동까지 macOS 장치 목록에 기존 항목이 남아 있을 수 있습니다.

<a id="repair"></a>
## 가상 마이크 복구

| ‘기기’ 상태 | 조치 |
| --- | --- |
| dji-vibe-mic | 로드되었습니다. 클라이언트에서 ‘dji-vibe-mic’을 선택했는지 확인하세요. |
| 사용 중 · 무음 | 일시 정지 상태, 송신기 연결 및 수신기 권한을 확인하세요. |
| 로드 대기 중 또는 다시 로드 대기 중 | 재설치할 필요가 없습니다. 재생, 통화, 녹음을 끝낸 후 ‘오디오 재시작…’을 선택하세요. 승인하면 모든 앱의 오디오가 잠시 중단됩니다. 나중에 Mac을 재시동해도 됩니다. |
| 구성 요소 없음, 구성 요소 손상 또는 버전 불일치 | 받아쓰기를 종료하고 `brew reinstall --cask misakago/tap/dji-vibe-mic`을 실행한 뒤 ‘다시 확인’을 누르세요. |
| 사용할 수 없음 | ‘다시 확인’으로 다시 확인하세요. 해결되지 않으면 [문제 해결 절차](Docs/Hardware.md)를 참고하세요. |

## 소스에서 빌드

저장소 루트에서 `./Scripts/build.sh`를 실행합니다. 빌드만으로는 시스템에 설치되지 않습니다. 두 구성 요소를 설치하려면 다음 명령을 실행하세요.

```sh
./build/Delivery.noindex/Deploy install /Applications "$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)"
```

소스 설치본은 `./build/Delivery.noindex/Deploy remove-source /Applications`로 제거합니다. Homebrew 설치본은 Homebrew로 관리하세요. 별도 코덱이나 Blender를 설치할 필요가 없습니다. [테스트 및 배포](Docs/Distribution.md)를 참고하세요.

Mac에 복제한 Git 저장소에서 `./Scripts/verify.sh --full`을 실행하면 앱, 드라이버, 설치 과정을 로컬에서 테스트할 수 있습니다.

## 라이선스 및 참고 자료

직접 작성한 코드는 [MIT](LICENSE)로 배포합니다. [Google liblc3](Vendor/liblc3/UPSTREAM.txt)와 [Apache 2.0 라이선스](Vendor/liblc3/LICENSE)를 포함합니다. 아이콘과 3D 모델의 DJI 명판은 지원 기기를 식별하기 위한 것입니다. 상표는 각 권리자에게 귀속되며 프로젝트의 MIT 라이선스에 포함되지 않습니다.

- 프로토콜과 수신기는 [MicFlow](https://github.com/Lucas-learner/MicFlow) · [dji-mic-mini](https://github.com/josh-vincent/dji-mic-mini) · [mickey](https://github.com/shaanguan/mickey)를 참고했습니다.
