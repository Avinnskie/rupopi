/** Penolakan yang pesannya aman ditampilkan ke pengguna. */
export class Problem extends Error {
  constructor(
    readonly status: number,
    message: string,
    readonly fields?: Record<string, string>
  ) {
    super(message);
  }
}
