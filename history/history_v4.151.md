# guard.sh 편집기 열림 수정

- 날짜: 2026-12-18
- 발행 페이지: https://claude.ai/artifact/HhEYu2UmxSko5h8uef7hB9

## 1. 뭐 했는지

쉘 명령을 검사하는 `guard.sh`가 편집기 탭으로 계속 뜨던 것을 고쳤습니다.
훅이 스크립트 파일 경로만 실행해서 Windows가 그 파일을 편집기로 열고 있었습니다. 이제 Git Bash로 실행합니다.

```
뜨지않도록 해줘
```

## 2. 본 파일 / 바뀐 파일

- `sj-lab` `.claude/settings.json` · `CLAUDE.md` · `history/history_v4.151.md` (새 파일) · `history/web/artifact.html` · `history/web/index.html`

## 3. 구현한 내용

- ✓ 훅 명령을 `C:/Program Files/Git/bin/bash.exe .claude/hooks/guard.sh`로 바꿨습니다.
- ✓ 막는 조건은 그대로입니다. `git reset --hard`, `git push --force`, `claude`가 들어간 쉘 명령입니다.

## 4. 건드리지 않은 것

- `guard.sh` 내용과 막는 문구는 그대로입니다.
- 깃에는 남기지 않았습니다.

## 5. 예외 처리

- Git Bash가 그 경로에 없으면 훅이 실패합니다. 이 PC에는 `C:\Program Files\Git\bin\bash.exe`가 있습니다.

## 6. 확인한 것

- 막는 문구가 들어 있는 쉘 명령은 예전과 같이 "이 명령은 하네스에서 차단됩니다."로 막혔습니다.
- 설정은 창을 다시 열어야 다음 명령부터 반영될 수 있습니다.
