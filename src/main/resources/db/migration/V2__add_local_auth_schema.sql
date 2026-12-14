ALTER TABLE app_users
    ADD COLUMN email_verified_at TIMESTAMPTZ;

CREATE TABLE user_password_credentials (
    user_id UUID PRIMARY KEY,
    password_hash TEXT NOT NULL,
    password_updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT user_password_credentials_user_fk FOREIGN KEY (user_id) REFERENCES app_users (id) ON DELETE RESTRICT,
    CONSTRAINT user_password_credentials_password_hash_nonblank CHECK (password_hash ~ '[^[:space:]]')
);
