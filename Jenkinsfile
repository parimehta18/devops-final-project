// Task 5: checkout -> build JAR -> push to Nexus
// Jenkins setup needed: Global Tool Config -> Maven named "maven-3";
// Credentials -> Username/password with ID "nexus-credentials".
pipeline {
  agent any
  tools { maven 'maven-3' }
  stages {
    stage('Checkout') {
      steps { checkout scm }
    }
    stage('Build JAR') {
      steps {
        sh 'mvn -B clean package'
        archiveArtifacts artifacts: 'target/*.jar', fingerprint: true
      }
    }
    stage('Push to Nexus') {
      steps {
        withCredentials([usernamePassword(credentialsId: 'nexus-credentials',
                                          usernameVariable: 'NEXUS_USER',
                                          passwordVariable: 'NEXUS_PASS')]) {
          sh '''
            cat > settings.xml <<XML
<settings>
  <servers>
    <server>
      <id>nexus</id>
      <username>${NEXUS_USER}</username>
      <password>${NEXUS_PASS}</password>
    </server>
  </servers>
</settings>
XML
            mvn -B -s settings.xml deploy -DskipTests
            rm -f settings.xml
          '''
        }
      }
    }
  }
}
