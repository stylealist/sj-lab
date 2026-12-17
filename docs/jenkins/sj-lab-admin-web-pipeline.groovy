// sj-lab-admin-web (관리자 페이지 화면) 배포 파이프라인 — Jenkins 잡의 [Pipeline script] 에 붙여 넣는 내용
// sj-lab-estate-web 잡과 같은 구조다(도구·빌드 명령·스테이징 바꿔치기 방식 동일).
//
// ── 무엇을 배포하나 ─────────────────────────────────────────────────────────
//     /home/kuber-volume/sj-lab-webserver/html/          ← 허브(sj-lab-hub)
//     /home/kuber-volume/sj-lab-webserver/html/map/      ← 지도(sj-lab-mapservice)
//     /home/kuber-volume/sj-lab-webserver/html/openapi/  ← API 활용 페이지
//     /home/kuber-volume/sj-lab-webserver/html/estate/   ← 임장 노트(sj-lab-estate-web)
//     /home/kuber-volume/sj-lab-webserver/html/admin/    ← 이 잡(sj-lab-admin-web)
//
// **잡에 넣을 때는 이 .groovy 파일을 그대로 붙여 넣을 것.**

pipeline {
  agent any

  environment {
    BUILD_DIR   = "build"
    STAGING_DIR = "/respal/deploy-admin"                             // 이 잡 전용 스테이징 (신규)
    WEB_DIR     = "/home/kuber-volume/sj-lab-webserver/html/admin"   // 최종 위치
    SSH_SERVER  = "sj-lab-master"
  }

  tools {
    nodejs 'node-18'
  }

  stages {
    stage('Clone Repository') {
      steps {
        git branch: 'main', url: 'https://github.com/stylealist/sj-lab-admin-web.git'
      }
    }

    stage('Install Dependencies') {
      steps {
        sh 'npm install'
      }
    }

    stage('Build React App') {
      steps {
        sh 'npm run build'
        sh 'test -f build/index.html'
      }
    }

    stage('Deploy to Kubernetes Node') {
      steps {
        script {
          sshPublisher(
            publishers: [
              sshPublisherDesc(
                configName: "${env.SSH_SERVER}",
                transfers: [
                  sshTransfer(
                    sourceFiles: "${env.BUILD_DIR}/**",
                    removePrefix: "${env.BUILD_DIR}",
                    remoteDirectory: "${env.STAGING_DIR}",
                    cleanRemote: true,
                    flatten: false,

                    execCommand: '''
                        set -eu
                        SRC=/respal/deploy-admin
                        DST=/home/kuber-volume/sj-lab-webserver/html/admin

                        if [ ! -f "$SRC/index.html" ]; then
                            echo "index.html 없음 - 배포 중단"
                            exit 1
                        fi
                        mkdir -p "$DST"

                        if command -v rsync; then
                            rsync -a --delete "$SRC"/ "$DST"/
                        else
                            NEW="$DST.new"
                            OLD="$DST.old"
                            rm -rf "$NEW" "$OLD"
                            mkdir -p "$NEW"
                            tar -C "$SRC" -cf - . | tar -C "$NEW" -xf -
                            if [ -d "$DST" ]; then
                                mv "$DST" "$OLD"
                            fi
                            mv "$NEW" "$DST"
                            rm -rf "$OLD"
                        fi

                        echo "관리자 페이지 화면 배포 완료: $DST"
                        ls -al "$DST"
                    '''
                  )
                ],
                verbose: true
              )
            ]
          )
        }
      }
    }

    stage('Verify') {
      steps {
        sh '''
            set -eu
            curl -fsS https://sj-lab.co.kr/admin/ | grep -q 'name="sj-lab-site" content="admin"' \
                || { echo "❌ /admin/ 이 관리자 페이지가 아니다 - html/admin 와 nginx location 확인 필요"; exit 1; }
            curl -fsS https://sj-lab.co.kr/ | grep -q 'bundle' \
                || { echo "❌ 허브 확인 실패"; exit 1; }
            echo "✅ 관리자 페이지·허브 모두 정상"
        '''
      }
    }
  }

  post {
    success {
      echo '✅ 관리자 페이지 화면이 Kubernetes 웹서버에 배포되었습니다!'
    }
    failure {
      echo '❌ 빌드 또는 배포 실패!'
    }
  }
}

// ── 처음 배포할 때 ───────────────────────────────────────────────────────────
// 1) 웹서버 노드에 스테이징 경로를 만들어 둔다: mkdir -p /respal/deploy-admin
// 2) nginx 의 location /admin/ 설정(sj-lab-k8s-manifests/sj-lab-webserver/files/nginx-set.conf)이
//    반영돼 있어야 한다.
// 3) 백엔드(sj-lab-admin)와 게이트웨이 /admin 라우트, admin-credentials Secret 이 먼저 배포돼 있어야 한다.
