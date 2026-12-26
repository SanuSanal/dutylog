-- A day without a row counts as off, so only off days with a comment need one.
DELETE FROM duties
WHERE type = 'O' AND trim(comment, ' ' || char(9, 10, 13)) = '';
