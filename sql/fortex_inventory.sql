-- Fortex Inventory
-- One row per inventory: player:<identifier>, trunk:<plate>, glovebox:<plate>, stash:<id>[:<identifier>]
CREATE TABLE IF NOT EXISTS `fortex_inventories` (
    `id`         VARCHAR(120) NOT NULL,
    `data`       LONGTEXT     NOT NULL,
    `updated_at` TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
