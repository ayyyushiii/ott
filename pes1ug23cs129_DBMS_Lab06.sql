USE fest_database;



-- TASK 1: TRIGGERS


DELIMITER //
CREATE TRIGGER trg_update_stock
AFTER INSERT ON purchased
FOR EACH ROW
BEGIN
    UPDATE stall_items
    SET total_quantity = total_quantity - NEW.quantity
    WHERE stall_id = NEW.stall_id
      AND item_name = NEW.item_name;
END //
DELIMITER ;


DELIMITER //
CREATE TRIGGER trg_limit_quantity
BEFORE INSERT ON purchased
FOR EACH ROW
BEGIN
    IF NEW.quantity > 5 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Cannot purchase more than 5 units at once.';
    END IF;
END //
DELIMITER ;

-- TASK 2: PROCEDURES


DELIMITER //
CREATE PROCEDURE GetStallSales(IN p_stall_id VARCHAR(10))
BEGIN
    SELECT s.stall_id, s.name AS stall_name,
           SUM(si.price_per_unit * p.quantity) AS total_revenue
    FROM stall s
    JOIN stall_items si ON s.stall_id = si.stall_id
    JOIN purchased p ON si.stall_id = p.stall_id AND si.item_name = p.item_name
    WHERE s.stall_id = p_stall_id
    GROUP BY s.stall_id, s.name;
END //
DELIMITER ;


DELIMITER //
CREATE PROCEDURE RegisterParticipant(
    IN p_event_id VARCHAR(10),
    IN p_srn CHAR(5),
    IN p_registration_id VARCHAR(10)
)
BEGIN
    INSERT INTO registration (event_id, SRN, registration_id)
    VALUES (p_event_id, p_srn, p_registration_id);
END //
DELIMITER ;


-- TASK 3: FUNCTIONS


DELIMITER //
CREATE FUNCTION GetEventCost(p_event_id VARCHAR(10))
RETURNS DECIMAL(10,2)
DETERMINISTIC
BEGIN
    DECLARE event_price DECIMAL(10,2);
    SELECT price INTO event_price
    FROM event
    WHERE event_id = p_event_id;
    RETURN event_price;
END //
DELIMITER ;



DELIMITER //
CREATE FUNCTION GetParticipantPurchaseTotal(p_srn CHAR(5))
RETURNS DECIMAL(10,2)
DETERMINISTIC
BEGIN
    DECLARE total_spent DECIMAL(10,2);
    SELECT SUM(si.price_per_unit * p.quantity)
    INTO total_spent
    FROM purchased p
    JOIN stall_items si ON p.stall_id = si.stall_id AND p.item_name = si.item_name
    WHERE p.SRN = p_srn;
    RETURN IFNULL(total_spent, 0);
END //
DELIMITER ;