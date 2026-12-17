// sj-lab-admin (관리자 페이지 조회 API) 배포 파이프라인 — Jenkins 잡의 [Pipeline script] 에 붙여 넣는 내용
// sj-lab-estate 잡과 같은 구조다(도구·스테이지 구성·자격 증명 동일).
//
// ── 흐름 ────────────────────────────────────────────────────────────────────
//     jar 빌드 → 이미지 빌드·push(NCP 레지스트리)
//   → sj-lab-k8s-manifests 의 sj-lab-admin/values.yaml 에서 image.tag 를 빌드번호로 커밋
//   → ArgoCD 가 동기화(selfHeal·prune) → 롤아웃
//
// ── 자격 증명 (docs/k8s-secrets.md, 값은 Jenkins 에만 있다) ──────────────────
//     github_login : 저장소 checkout
//     ncp-api-key  : NCP 레지스트리 docker login (Access Key / Secret Key)
//     GitHub_token : 매니페스트 저장소에 image.tag 커밋·push

pipeline {
    agent any

    environment {
        IMAGE_TAG  = "${env.BUILD_NUMBER}"
        IMAGE_NAME = "sj-lab-admin"
        REGISTRY   = "sj-lab-registry.kr.ncr.ntruss.com"
        CHART_DIR  = "sj-lab-admin"
    }

    tools {
        maven 'MAVEN_3.9.6'
    }

    triggers {
        githubPush()
    }

    stages {
        stage('Workspace Cleanup') {
            steps {
                deleteDir()
            }
        }

        stage('Checkout') {
            steps {
                git branch: 'main',
                    credentialsId: 'github_login',
                    url: 'https://github.com/stylealist/sj-lab-admin.git'
            }
        }

        stage('Build') {
            steps {
                sh 'mvn clean package -DskipTests'
                sh 'test -f target/sj-lab-admin.jar'
            }
        }

        stage('Docker Build') {
            steps {
                withCredentials([usernamePassword(credentialsId: 'ncp-api-key', usernameVariable: 'NCP_ACCESS_KEY', passwordVariable: 'NCP_SECRET_KEY')]) {
                    sh '''
                        echo "$NCP_SECRET_KEY" | docker login ${REGISTRY} -u "$NCP_ACCESS_KEY" --password-stdin
                        docker build -t ${IMAGE_NAME}:${IMAGE_TAG} -t ${REGISTRY}/${IMAGE_NAME}:${IMAGE_TAG} .
                        docker push ${REGISTRY}/${IMAGE_NAME}:${IMAGE_TAG}
                    '''
                }
            }
        }

        stage('Update Kubernetes Manifest') {
            steps {
                withCredentials([string(credentialsId: 'GitHub_token', variable: 'GIT_TOKEN')]) {
                    sh '''
                        rm -rf sj-lab-k8s-manifests
                        git config --global user.email "stylealist@gmail.com"
                        git config --global user.name "stylealist"

                        git clone https://stylealist:${GIT_TOKEN}@github.com/stylealist/sj-lab-k8s-manifests.git
                        cd sj-lab-k8s-manifests

                        sed -i "s|^\\( *tag: *\\).*|\\1${IMAGE_TAG}|" ${CHART_DIR}/values.yaml
                        grep -n "tag:" ${CHART_DIR}/values.yaml

                        git add ${CHART_DIR}/values.yaml
                        if git diff --cached --quiet; then
                            echo "변경 없음 - 커밋 생략"
                        else
                            git commit -m "Update ${IMAGE_NAME} image tag to ${IMAGE_TAG} from Jenkins"
                            git push origin main
                        fi
                    '''
                }
            }
        }

        stage('Verify') {
            steps {
                sh '''
                    set -eu
                    DEADLINE=$(( $(date +%s) + 300 ))
                    ATTEMPT=0
                    until curl -fsS --max-time 10 https://api.sj-lab.co.kr/admin/status -o status.json; do
                        ATTEMPT=$((ATTEMPT + 1))
                        if [ "$(date +%s)" -ge "$DEADLINE" ]; then
                            echo "❌ 배포 확인 실패(5분 초과): /admin/status 가 응답하지 않는다"
                            echo "   ArgoCD 에 sj-lab-admin Application 이 등록돼 있는지, 게이트웨이 /admin 라우트가 배포됐는지 확인할 것."
                            exit 1
                        fi
                        echo "대기 중... (${ATTEMPT}회)"
                        sleep 10
                    done
                    cat status.json
                    if grep -q '"db_ready":[ ]*true' status.json; then
                        echo "✅ 관리자 조회 서비스 배포 완료 (DB 접속 준비됨)"
                    else
                        echo "⚠️ 서비스는 떴지만 DB 접속이 준비되지 않았다(db_ready:false)."
                    fi
                '''
            }
        }
    }

    post {
        success {
            echo '✅ 관리자 조회 서비스(sj-lab-admin)가 배포되었습니다!'
        }
        failure {
            echo '❌ 빌드 또는 배포 실패!'
        }
    }
}
