-- 1. procedure phụ: chuyên trách dò tìm giường trống
drop procedure if exists find_available_bed;
delimiter //
create procedure find_available_bed(
    in p_dept_id int, 
    out p_bed_id int
)
begin
    -- tìm giường đầu tiên có trạng thái 'available' tại khoa được yêu cầu
    select bed_id into p_bed_id 
    from beds 
    where dept_id = p_dept_id and status = 'available' 
    limit 1;
end //
delimiter ;

-- 2. procedure master: điều phối chuyển khoa "1 chạm"
drop procedure if exists transfer_patient;
delimiter //
create procedure transfer_patient(
    in p_patient_id int, 
    in p_dept_id int,
    out p_new_bed_id int,
    out p_message varchar(255)
)
begin
    declare v_current_status varchar(50);
    declare v_old_bed_id int;
    declare v_dept_name varchar(100);
    declare v_found_bed_id int;

    -- lấy thông trạng thái hồ sơ và giường hiện tại của bệnh nhân
    select status, current_bed_id into v_current_status, v_old_bed_id 
    from patients 
    where patient_id = p_patient_id;

    -- lấy tên khoa để phục vụ thông báo
    select dept_name into v_dept_name from departments where dept_id = p_dept_id;

    -- bẫy dữ liệu: bệnh nhân đã xuất viện (completed)
    if v_current_status = 'completed' then
        set p_new_bed_id = null;
        set p_message = 'lỗi: bệnh nhân đã xuất viện, không thể chuyển khoa.';
    
    -- bẫy dữ liệu: khoa đến không tồn tại
    elseif v_dept_name is null then
        set p_new_bed_id = null;
        set p_message = 'lỗi: mã khoa chuyển đến không tồn tại.';

    else
        -- gọi procedure phụ để tìm giường trống
        call find_available_bed(p_dept_id, v_found_bed_id);

        -- bẫy overbooking: hết giường trống
        if v_found_bed_id is null then
            set p_new_bed_id = null;
            set p_message = concat('từ chối: khoa ', v_dept_name, ' đã hết giường.');
        else
            -- thực hiện chuyển giường (quy trình an toàn)
            -- bước 1: giải phóng giường cũ
            update beds set status = 'available' where bed_id = v_old_bed_id;
            
            -- bước 2: khóa giường mới
            update beds set status = 'occupied' where bed_id = v_found_bed_id;
            
            -- bước 3: cập nhật thông tin bệnh nhân
            update patients set current_bed_id = v_found_bed_id where patient_id = p_patient_id;

            set p_new_bed_id = v_found_bed_id;
            set p_message = 'chuyển khoa thành công.';
        end if;
    end if;
end //
delimiter ;