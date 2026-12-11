export type DepositChannel = 'telebirr' | 'cbe';

export type DepositAccount = {
  channel: DepositChannel;
  label: string;
  accountNumber: string;
  accountName: string | null;
};

/**
 * Where members send money for a wallet top-up. Override with
 * WALLET_TELEBIRR_NUMBER / WALLET_CBE_ACCOUNT (and *_NAME for the holder).
 */
export function depositAccounts(): DepositAccount[] {
  return [
    {
      channel: 'telebirr',
      label: 'Telebirr',
      accountNumber: process.env.WALLET_TELEBIRR_NUMBER ?? '0916466693',
      accountName: process.env.WALLET_TELEBIRR_NAME || null,
    },
    {
      channel: 'cbe',
      label: 'CBE (Commercial Bank of Ethiopia)',
      accountNumber: process.env.WALLET_CBE_ACCOUNT ?? '1000281513536',
      accountName: process.env.WALLET_CBE_NAME || null,
    },
  ];
}
