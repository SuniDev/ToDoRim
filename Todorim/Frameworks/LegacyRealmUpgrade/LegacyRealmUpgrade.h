#ifndef LEGACY_REALM_UPGRADE_H
#define LEGACY_REALM_UPGRADE_H

#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

/// 2019년 Realm(파일 포맷 5~9)으로 만든 DB 파일을, 현재 Realm이 열 수 있는 포맷(23)으로 바꾼다.
///
/// - path 파일을 그 자리에서 바꾼다. 반드시 원본이 아닌 복사본의 경로를 넘길 것.
/// - 테이블·컬럼·값은 바꾸지 않는다. 스키마 마이그레이션은 앱의 RealmManager가 한다.
/// - 반환값: 성공 0, 실패 1. 실패하면 message에 이유를 담는다.
int legacy_realm_upgrade(const char *path, char *message, size_t message_size);

#ifdef __cplusplus
}
#endif

#endif
