CREATE TABLE IF NOT EXISTS managed_admin_account (
  id TINYINT PRIMARY KEY CHECK (id = 1),
  user_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin UNIQUE,
  FOREIGN KEY (user_id) REFERENCES app_users(id) ON DELETE SET NULL
) ENGINE=InnoDB;

INSERT INTO managed_admin_account (id) VALUES (1) ON DUPLICATE KEY UPDATE id = id;
