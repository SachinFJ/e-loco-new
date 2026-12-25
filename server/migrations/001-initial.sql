CREATE TABLE IF NOT EXISTS app_users (
  id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
  email VARCHAR(254) COLLATE utf8mb4_bin NOT NULL UNIQUE,
  name VARCHAR(120) NOT NULL DEFAULT '',
  cms_id VARCHAR(40) NOT NULL DEFAULT '',
  password_hash CHAR(161) CHARACTER SET ascii COLLATE ascii_bin,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS user_sessions (
  token_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
  user_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  audience ENUM('app', 'admin') NOT NULL,
  expires_at DATETIME(3) NOT NULL,
  FOREIGN KEY (user_id) REFERENCES app_users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS tsd_entries (
  id VARCHAR(160) COLLATE utf8mb4_bin PRIMARY KEY,
  article_key VARCHAR(160) COLLATE utf8mb4_bin NOT NULL,
  locale ENUM('en', 'hi') NOT NULL,
  family ENUM('three-phase', 'conventional', 'emu-memu','traffic') NOT NULL,
  section ENUM('quick', 'faults', 'equipment', 'circuits', 'brakes', 'instructions', 'reference') NOT NULL,
  title VARCHAR(350) NOT NULL,
  fault_code VARCHAR(40) NOT NULL DEFAULT '',
  body_html MEDIUMTEXT NOT NULL,
  search_text MEDIUMTEXT NOT NULL,
  source_label VARCHAR(100) NOT NULL,
  source_file VARCHAR(255) NOT NULL,
  published BOOLEAN NOT NULL DEFAULT TRUE,
  edited_at DATETIME(3),
  edited_by CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,
  fault_groups JSON NOT NULL,
  directory_group VARCHAR(32) NOT NULL DEFAULT '',
  directory_order INT NOT NULL DEFAULT 0,
  quiz_data JSON,
  FOREIGN KEY (edited_by) REFERENCES app_users(id),
  INDEX tsd_entries_navigation (family, section, locale, title),
  INDEX tsd_entries_translations (article_key, locale)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS tsd_media (
  id CHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
  content_type ENUM('image/jpeg', 'image/png') NOT NULL,
  bytes LONGBLOB NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS tsd_catalog (
  id INT PRIMARY KEY CHECK (id = 1),
  revision INT NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT INTO tsd_catalog (id, revision) VALUES (1, 0) ON DUPLICATE KEY UPDATE id = id;
