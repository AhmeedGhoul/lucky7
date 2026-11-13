-- V15: a read-only role. Viewers see everything and change nothing (enforced by RolesGuard).
ALTER TYPE "Role" ADD VALUE 'VIEWER';
