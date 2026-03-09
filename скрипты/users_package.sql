create or replace PACKAGE shop_users_api AUTHID DEFINER AS
  -- Админские процедуры (требуют ID администратора)
  PROCEDURE add_user(
    p_admin_id  IN NUMBER,
    p_login     IN VARCHAR2, 
    p_full_name IN VARCHAR2, 
    p_email     IN VARCHAR2, 
    p_role      IN VARCHAR2
  );
  
  PROCEDURE update_user(
    p_current_user_id IN NUMBER,
    p_target_user_id  IN NUMBER,
    p_full_name       IN VARCHAR2, 
    p_email           IN VARCHAR2, 
    p_role            IN VARCHAR2
  );
  
  PROCEDURE delete_user(
    p_admin_id       IN NUMBER,
    p_target_user_id IN NUMBER
  );
  
  PROCEDURE block_user(
    p_admin_id       IN NUMBER,
    p_target_user_id IN NUMBER
  );

  -- Клиентские процедуры (публичные или для текущего пользователя)
  PROCEDURE register_user(
    p_login     IN VARCHAR2, 
    p_full_name IN VARCHAR2, 
    p_email     IN VARCHAR2
  );
  
  PROCEDURE update_self_user(
    p_user_id   IN NUMBER, 
    p_full_name IN VARCHAR2, 
    p_email     IN VARCHAR2
  );
  
  PROCEDURE deactivate_self_user(
    p_user_id IN NUMBER
  );
END shop_users_api;
/

create or replace PACKAGE BODY shop_users_api AS

  -- Вспомогательная функция для проверки роли
  FUNCTION check_user_role(p_user_id IN NUMBER, p_expected_role IN VARCHAR2) RETURN BOOLEAN IS
    v_role shop_users.role_name%TYPE;
  BEGIN
    SELECT role_name INTO v_role
    FROM shop_users
    WHERE user_id = p_user_id AND is_active = 'Y';
    
    RETURN v_role = p_expected_role;
  EXCEPTION
    WHEN OTHERS THEN
      RETURN FALSE;
  END check_user_role;

  -------------------------------------------------------------------
  -- Добавление пользователя (только для администратора)
  -------------------------------------------------------------------
  PROCEDURE add_user(
    p_admin_id  IN NUMBER,     -- ID администратора, который выполняет операцию
    p_login     IN VARCHAR2, 
    p_full_name IN VARCHAR2, 
    p_email     IN VARCHAR2, 
    p_role      IN VARCHAR2
  ) IS
    v_login_clean VARCHAR2(100);
    v_email_clean VARCHAR2(200);
    v_role_upper  VARCHAR2(50);
  BEGIN
    -- Проверка прав администратора
    IF NOT check_user_role(p_admin_id, 'ADMIN') THEN
      RAISE_APPLICATION_ERROR(-20308, 'Доступ запрещен. Требуются права администратора');
    END IF;
    
    -- Остальной код (как был)...
    v_login_clean := UPPER(TRIM(p_login));
    IF v_login_clean IS NULL OR LENGTH(v_login_clean) < 3 THEN
      RAISE_APPLICATION_ERROR(-20301, 'Логин должен содержать минимум 3 символа');
    END IF;
    
    IF p_full_name IS NULL OR LENGTH(TRIM(p_full_name)) < 2 THEN
      RAISE_APPLICATION_ERROR(-20302, 'Полное имя должно содержать минимум 2 символа');
    END IF;
    
    v_role_upper := UPPER(TRIM(p_role));
    IF v_role_upper NOT IN ('ADMIN', 'USER') THEN
      RAISE_APPLICATION_ERROR(-20303, 'Некорректная роль. Допустимо: ADMIN, USER');
    END IF;
    
    IF p_email IS NOT NULL THEN
      v_email_clean := LOWER(TRIM(p_email));
    END IF;
    
    -- Проверка дубликатов
    DECLARE
      v_exists NUMBER;
    BEGIN
      SELECT COUNT(*) INTO v_exists
      FROM shop_users
      WHERE UPPER(login) = v_login_clean;
      
      IF v_exists > 0 THEN
        RAISE_APPLICATION_ERROR(-20304, 'Логин уже занят');
      END IF;
      
      IF v_email_clean IS NOT NULL THEN
        SELECT COUNT(*) INTO v_exists
        FROM shop_users
        WHERE LOWER(email) = v_email_clean;
        
        IF v_exists > 0 THEN
          RAISE_APPLICATION_ERROR(-20305, 'Email уже используется');
        END IF;
      END IF;
    END;
    
    INSERT INTO shop_users(login, full_name, email, role_name, is_active)
    VALUES (v_login_clean, TRIM(p_full_name), v_email_clean, v_role_upper, 'Y');
    
    COMMIT;
    
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20306, 'Нарушение уникальности (логин или email)');
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20307, 'Ошибка добавления пользователя: ' || SQLERRM);
  END add_user;

  -------------------------------------------------------------------
  -- Обновление пользователя 
  -- Администратор может обновлять любого, пользователь - только себя
  -------------------------------------------------------------------
  PROCEDURE update_user(
    p_current_user_id IN NUMBER,   -- Кто выполняет операцию
    p_target_user_id  IN NUMBER,   -- Кого обновляем
    p_full_name       IN VARCHAR2, 
    p_email           IN VARCHAR2, 
    p_role            IN VARCHAR2
  ) IS
    v_current_email VARCHAR2(200);
    v_is_admin BOOLEAN;
  BEGIN
    -- Проверка прав
    v_is_admin := check_user_role(p_current_user_id, 'ADMIN');
    
    IF NOT v_is_admin AND p_current_user_id != p_target_user_id THEN
      RAISE_APPLICATION_ERROR(-20328, 'Доступ запрещен. Вы можете обновлять только свой профиль');
    END IF;
    
    -- Пользователь не может менять свою роль
    IF NOT v_is_admin AND p_role IS NOT NULL THEN
      RAISE_APPLICATION_ERROR(-20329, 'Вы не можете изменять свою роль');
    END IF;
    
    -- Валидация ID
    IF p_target_user_id IS NULL OR p_target_user_id <= 0 THEN
      RAISE_APPLICATION_ERROR(-20321, 'ID пользователя должен быть положительным числом');
    END IF;
    
    -- Проверка существования
    DECLARE
      v_exists NUMBER;
    BEGIN
      SELECT COUNT(*), email INTO v_exists, v_current_email
      FROM shop_users
      WHERE user_id = p_target_user_id
      GROUP BY email;
      
      IF v_exists = 0 THEN
        RAISE_APPLICATION_ERROR(-20322, 'Пользователь не найден');
      END IF;
    END;
    
    -- Валидация новых данных
    IF p_full_name IS NOT NULL AND LENGTH(TRIM(p_full_name)) < 2 THEN
      RAISE_APPLICATION_ERROR(-20323, 'Полное имя должно содержать минимум 2 символа');
    END IF;
    
    IF p_role IS NOT NULL AND UPPER(TRIM(p_role)) NOT IN ('ADMIN', 'USER') THEN
      RAISE_APPLICATION_ERROR(-20324, 'Некорректная роль');
    END IF;
    
    -- Проверка дубликатов email
    IF p_email IS NOT NULL AND LOWER(TRIM(p_email)) != LOWER(NVL(v_current_email, '')) THEN
      DECLARE
        v_email_exists NUMBER;
      BEGIN
        SELECT COUNT(*) INTO v_email_exists
        FROM shop_users
        WHERE LOWER(email) = LOWER(TRIM(p_email));
        
        IF v_email_exists > 0 THEN
          RAISE_APPLICATION_ERROR(-20325, 'Email уже используется другим пользователем');
        END IF;
      END;
    END IF;
    
    -- Обновление
    UPDATE shop_users
    SET full_name = COALESCE(TRIM(p_full_name), full_name),
        email = CASE WHEN p_email IS NOT NULL THEN LOWER(TRIM(p_email)) ELSE email END,
        role_name = CASE WHEN p_role IS NOT NULL THEN UPPER(TRIM(p_role)) ELSE role_name END
    WHERE user_id = p_target_user_id;
    
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20326, 'Пользователь не был обновлен');
    END IF;
    
    COMMIT;
    
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20327, 'Email уже используется');
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20330, 'Ошибка обновления пользователя: ' || SQLERRM);
  END update_user;

  -------------------------------------------------------------------
  -- Удаление пользователя (только для администратора)
  -------------------------------------------------------------------
  PROCEDURE delete_user(
    p_admin_id       IN NUMBER,  -- ID администратора
    p_target_user_id IN NUMBER   -- ID пользователя для удаления
  ) IS
    v_login VARCHAR2(100);
  BEGIN
    -- Проверка прав
    IF NOT check_user_role(p_admin_id, 'ADMIN') THEN
      RAISE_APPLICATION_ERROR(-20348, 'Доступ запрещен. Требуются права администратора');
    END IF;
    
    -- Администратор не может удалить сам себя
    IF p_admin_id = p_target_user_id THEN
      RAISE_APPLICATION_ERROR(-20349, 'Администратор не может удалить свой аккаунт');
    END IF;
    
    -- Валидация
    IF p_target_user_id IS NULL OR p_target_user_id <= 0 THEN
      RAISE_APPLICATION_ERROR(-20341, 'ID пользователя должен быть положительным числом');
    END IF;
    
    -- Проверка существования
    BEGIN
      SELECT login INTO v_login
      FROM shop_users
      WHERE user_id = p_target_user_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20342, 'Пользователь не найден');
    END;
    
    -- Проверка зависимостей
    DECLARE
      v_orders_count NUMBER;
    BEGIN
      SELECT COUNT(*) INTO v_orders_count
      FROM orders
      WHERE user_id = p_target_user_id;
      
      IF v_orders_count > 0 THEN
        RAISE_APPLICATION_ERROR(-20343, 'Нельзя удалить пользователя с заказами');
      END IF;
      
      -- Очищаем корзину
      DELETE FROM cart_items WHERE user_id = p_target_user_id;
    END;
    
    -- Удаление
    DELETE FROM shop_users WHERE user_id = p_target_user_id;
    
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20344, 'Пользователь не был удален');
    END IF;
    
    COMMIT;
    
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20345, 'Ошибка удаления пользователя: ' || SQLERRM);
  END delete_user;

  -------------------------------------------------------------------
  -- Блокировка пользователя (только для администратора)
  -------------------------------------------------------------------
  PROCEDURE block_user(
    p_admin_id       IN NUMBER,  -- ID администратора
    p_target_user_id IN NUMBER   -- ID пользователя для блокировки
  ) IS
    v_login VARCHAR2(100);
  BEGIN
    -- Проверка прав
    IF NOT check_user_role(p_admin_id, 'ADMIN') THEN
      RAISE_APPLICATION_ERROR(-20358, 'Доступ запрещен. Требуются права администратора');
    END IF;
    
    -- Администратор не может заблокировать сам себя
    IF p_admin_id = p_target_user_id THEN
      RAISE_APPLICATION_ERROR(-20359, 'Администратор не может заблокировать свой аккаунт');
    END IF;
    
    -- Валидация
    IF p_target_user_id IS NULL OR p_target_user_id <= 0 THEN
      RAISE_APPLICATION_ERROR(-20351, 'ID пользователя должен быть положительным числом');
    END IF;
    
    -- Проверка и блокировка
    BEGIN
      SELECT login INTO v_login
      FROM shop_users
      WHERE user_id = p_target_user_id AND is_active = 'Y';
      
      UPDATE shop_users 
      SET is_active = 'N' 
      WHERE user_id = p_target_user_id;
      
      IF SQL%ROWCOUNT = 0 THEN
        RAISE_APPLICATION_ERROR(-20352, 'Пользователь не найден или уже заблокирован');
      END IF;
      
      COMMIT;
      
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20353, 'Пользователь не найден или уже заблокирован');
    END;
    
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20354, 'Ошибка блокировки пользователя: ' || SQLERRM);
  END block_user;

  -------------------------------------------------------------------
  -- Регистрация пользователя (публичная)
  -------------------------------------------------------------------
  PROCEDURE register_user(
    p_login     IN VARCHAR2, 
    p_full_name IN VARCHAR2, 
    p_email     IN VARCHAR2
  ) IS
  BEGIN
    -- Для регистрации создаем "виртуального" администратора ID = -1
    -- или просто вызываем add_user без проверки прав
    DECLARE
      v_login_clean VARCHAR2(100);
      v_email_clean VARCHAR2(200);
    BEGIN
      v_login_clean := UPPER(TRIM(p_login));
      IF v_login_clean IS NULL OR LENGTH(v_login_clean) < 3 THEN
        RAISE_APPLICATION_ERROR(-20301, 'Логин должен содержать минимум 3 символа');
      END IF;
      
      IF p_full_name IS NULL OR LENGTH(TRIM(p_full_name)) < 2 THEN
        RAISE_APPLICATION_ERROR(-20302, 'Полное имя должно содержать минимум 2 символа');
      END IF;
      
      IF p_email IS NOT NULL THEN
        v_email_clean := LOWER(TRIM(p_email));
      END IF;
      
      -- Проверка дубликатов
      DECLARE
        v_exists NUMBER;
      BEGIN
        SELECT COUNT(*) INTO v_exists
        FROM shop_users
        WHERE UPPER(login) = v_login_clean;
        
        IF v_exists > 0 THEN
          RAISE_APPLICATION_ERROR(-20304, 'Логин уже занят');
        END IF;
        
        IF v_email_clean IS NOT NULL THEN
          SELECT COUNT(*) INTO v_exists
          FROM shop_users
          WHERE LOWER(email) = v_email_clean;
          
          IF v_exists > 0 THEN
            RAISE_APPLICATION_ERROR(-20305, 'Email уже используется');
          END IF;
        END IF;
      END;
      
      INSERT INTO shop_users(login, full_name, email, role_name, is_active)
      VALUES (v_login_clean, TRIM(p_full_name), v_email_clean, 'USER', 'Y');
      
      COMMIT;
      
    EXCEPTION
      WHEN DUP_VAL_ON_INDEX THEN
        ROLLBACK;
        RAISE_APPLICATION_ERROR(-20306, 'Нарушение уникальности (логин или email)');
      WHEN OTHERS THEN
        ROLLBACK;
        RAISE_APPLICATION_ERROR(-20307, 'Ошибка регистрации: ' || SQLERRM);
    END;
    
  END register_user;

  -------------------------------------------------------------------
  -- Обновление профиля (самостоятельное)
  -------------------------------------------------------------------
  PROCEDURE update_self_user(
    p_user_id   IN NUMBER, 
    p_full_name IN VARCHAR2, 
    p_email     IN VARCHAR2
  ) IS
  BEGIN
    -- Вызываем update_user, где пользователь обновляет сам себя
    update_user(p_user_id, p_user_id, p_full_name, p_email, NULL);
    
  EXCEPTION
    WHEN OTHERS THEN
      RAISE_APPLICATION_ERROR(-20391, 'Ошибка обновления профиля: ' || SQLERRM);
  END update_self_user;

  -------------------------------------------------------------------
  -- Деактивация аккаунта (самостоятельная)
  -------------------------------------------------------------------
  PROCEDURE deactivate_self_user(p_user_id IN NUMBER) IS
    v_orders_count NUMBER;
    v_is_admin BOOLEAN;
  BEGIN
    -- Валидация
    IF p_user_id IS NULL OR p_user_id <= 0 THEN
      RAISE_APPLICATION_ERROR(-20401, 'ID пользователя должен быть положительным числом');
    END IF;
    
    -- Проверяем, не администратор ли
    v_is_admin := check_user_role(p_user_id, 'ADMIN');
    IF v_is_admin THEN
      RAISE_APPLICATION_ERROR(-20404, 'Администратор не может деактивировать свой аккаунт');
    END IF;
    
    -- Проверка активных заказов
    SELECT COUNT(*) INTO v_orders_count
    FROM orders
    WHERE user_id = p_user_id AND status IN ('NEW', 'PAID');
    
    IF v_orders_count > 0 THEN
      RAISE_APPLICATION_ERROR(-20402, 'Нельзя деактивировать аккаунт с активными заказами');
    END IF;
    
    -- Блокируем пользователя
    DECLARE
      v_login VARCHAR2(100);
    BEGIN
      SELECT login INTO v_login
      FROM shop_users
      WHERE user_id = p_user_id AND is_active = 'Y';
      
      UPDATE shop_users 
      SET is_active = 'N' 
      WHERE user_id = p_user_id;
      
      IF SQL%ROWCOUNT = 0 THEN
        RAISE_APPLICATION_ERROR(-20352, 'Пользователь не найден или уже заблокирован');
      END IF;
      
      -- Очищаем корзину
      DELETE FROM cart_items WHERE user_id = p_user_id;
      
      COMMIT;
      
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20353, 'Пользователь не найден или уже заблокирован');
    END;
    
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20403, 'Ошибка деактивации аккаунта: ' || SQLERRM);
  END deactivate_self_user;

END shop_users_api;
/